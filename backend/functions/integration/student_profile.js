const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { completeStudentProfile } = require('../src/complete_student_profile');

let app;
let auth;
let firestore;
const accountNames = [
  'new',
  'existing',
  'counsellor',
  'directory',
  'disabled',
  'profile-disabled',
  'admin',
  'external',
  'concurrent',
  'revoked',
];

function requestFor(name, displayName = 'Sample Registered Student') {
  return {
    auth: { uid: `registration-${name}-demo`, token: { auth_time: Math.floor(Date.now() / 1000) } },
    data: { displayName },
  };
}

async function removeAccount(name) {
  const uid = `registration-${name}-demo`;
  await firestore.collection('userProfiles').doc(uid).delete();
  await firestore.collection('accountDirectory').doc(uid).delete();
  try {
    await auth.deleteUser(uid);
  } catch (error) {
    if (error.code !== 'auth/user-not-found') {
      throw error;
    }
  }
}

before(async () => {
  if (process.env.GCLOUD_PROJECT !== 'demo-mindcare'
    || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099'
    || process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8080') {
    throw new Error('Integration tests require the local demo-mindcare emulators.');
  }
  app = initializeApp({ projectId: 'demo-mindcare' });
  auth = getAuth(app);
  firestore = getFirestore(app);

  for (const name of accountNames) {
    await removeAccount(name);
    let email = `registration.${name}@mindcare.test`;
    if (name === 'external') {
      email = 'registration@example.org';
    }
    await auth.createUser({
      uid: `registration-${name}-demo`,
      email,
      password: 'MindCareDemo123!',
      disabled: name === 'disabled',
    });
  }
});

after(async () => {
  if (app) {
    for (const name of accountNames) {
      await removeAccount(name);
    }
    await deleteApp(app);
  }
});

test('creates only a student profile and matching administrative directory record', async () => {
  const result = await completeStudentProfile(requestFor('new'));
  assert.deepEqual(result, { uid: 'registration-new-demo', profileCreated: true });

  const profile = await firestore.collection('userProfiles').doc(result.uid).get();
  const directory = await firestore.collection('accountDirectory').doc(result.uid).get();
  assert.deepEqual(profile.data(), {
    displayName: 'Sample Registered Student',
    role: 'student',
    status: 'active',
    authValidAfterSeconds: Math.floor(Date.parse((await auth.getUser(result.uid)).tokensValidAfterTime) / 1000),
    anonymousChat: true,
    notificationsEnabled: false,
    isOnDuty: false,
    workingStartMinutes: 540,
    workingEndMinutes: 1020,
  });
  assert.equal(directory.data().role, 'student');
  assert.equal(directory.data().email, 'registration.new@mindcare.test');
  assert.ok(directory.data().createdAt);
});

test('retry does not overwrite an existing name, preferences or creation timestamp', async () => {
  const first = await completeStudentProfile(requestFor('existing', 'Original Sample Name'));
  const profileReference = firestore.collection('userProfiles').doc(first.uid);
  const directoryReference = firestore.collection('accountDirectory').doc(first.uid);
  await profileReference.update({ anonymousChat: false, notificationsEnabled: true });
  const originalDirectory = await directoryReference.get();

  const retry = await completeStudentProfile(requestFor('existing', 'Changed Sample Name'));
  assert.equal(retry.profileCreated, false);
  const savedProfile = await profileReference.get();
  const savedDirectory = await directoryReference.get();
  assert.equal(savedProfile.data().displayName, 'Original Sample Name');
  assert.equal(savedProfile.data().anonymousChat, false);
  assert.equal(savedProfile.data().notificationsEnabled, true);
  assert.equal(
    savedDirectory.data().createdAt.toMillis(),
    originalDirectory.data().createdAt.toMillis(),
  );
});

test('revoked registration sessions cannot create a missing profile and a fresh session can', async () => {
  const oldRequest = requestFor('revoked');
  await new Promise((resolve) => setTimeout(resolve, 1300));
  await auth.revokeRefreshTokens(oldRequest.auth.uid);
  await assert.rejects(completeStudentProfile(oldRequest), { code: 'unauthenticated' });
  assert.equal((await firestore.collection('userProfiles').doc(oldRequest.auth.uid).get()).exists, false);
  assert.equal((await firestore.collection('accountDirectory').doc(oldRequest.auth.uid).get()).exists, false);
  const result = await completeStudentProfile(requestFor('revoked'));
  assert.equal(result.profileCreated, true);
});

test('profile completion does not bypass a newer or malformed stored session cutoff', async () => {
  const reference = firestore.collection('userProfiles').doc('registration-existing-demo');
  const original = await reference.get();
  try {
    await reference.update({ authValidAfterSeconds: Math.floor(Date.now() / 1000) + 60 });
    await assert.rejects(completeStudentProfile(requestFor('existing')), { code: 'unauthenticated' });
    await reference.update({ authValidAfterSeconds: 'invalid' });
    await assert.rejects(completeStudentProfile(requestFor('existing')), { code: 'failed-precondition' });
  } finally {
    await reference.set(original.data());
  }
});

test('concurrent retries create one profile without overwriting its winning name', async () => {
  const results = await Promise.all([
    completeStudentProfile(requestFor('concurrent', 'First Sample Name')),
    completeStudentProfile(requestFor('concurrent', 'Second Sample Name')),
  ]);
  assert.equal(results.filter((result) => result.profileCreated).length, 1);
  const profile = await firestore.collection('userProfiles')
    .doc('registration-concurrent-demo').get();
  const savedName = profile.data().displayName;
  assert.ok(['First Sample Name', 'Second Sample Name'].includes(savedName));
  await completeStudentProfile(requestFor('concurrent', 'Third Sample Name'));
  const unchanged = await profile.ref.get();
  assert.equal(unchanged.data().displayName, savedName);
});

test('refuses existing counsellor profiles and directory identities', async () => {
  await firestore.collection('userProfiles').doc('registration-counsellor-demo').set({
    role: 'counsellor',
    status: 'active',
  });
  await firestore.collection('accountDirectory').doc('registration-directory-demo').set({
    role: 'counsellor',
    status: 'active',
  });
  await assert.rejects(completeStudentProfile(requestFor('counsellor')), {
    code: 'permission-denied',
  });
  await assert.rejects(completeStudentProfile(requestFor('directory')), {
    code: 'permission-denied',
  });
  const absentProfile = await firestore.collection('userProfiles')
    .doc('registration-directory-demo').get();
  assert.equal(absentProfile.exists, false);
});

test('refuses disabled Auth accounts and disabled profiles', async () => {
  await firestore.collection('userProfiles').doc('registration-profile-disabled-demo').set({
    role: 'student',
    status: 'disabled',
  });
  await assert.rejects(completeStudentProfile(requestFor('disabled')), {
    code: 'permission-denied',
  });
  await assert.rejects(completeStudentProfile(requestFor('profile-disabled')), {
    code: 'permission-denied',
  });
});

test('checks current administrative claims even when request claims are stale', async () => {
  await auth.setCustomUserClaims('registration-admin-demo', { admin: true });
  await assert.rejects(completeStudentProfile(requestFor('admin')), {
    code: 'permission-denied',
  });
});

test('refuses non-test demo email addresses without creating a profile', async () => {
  await assert.rejects(completeStudentProfile(requestFor('external')), {
    code: 'permission-denied',
  });
  const profile = await firestore.collection('userProfiles')
    .doc('registration-external-demo').get();
  assert.equal(profile.exists, false);
});
