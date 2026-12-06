const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const { after, before, beforeEach, test } = require('node:test');
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  setDoc,
  updateDoc,
  where,
} = require('firebase/firestore');

let testEnvironment;

function sampleProfile(role = 'student', status = 'active') {
  return {
    displayName: 'Sample User',
    role,
    status,
    anonymousChat: true,
    notificationsEnabled: false,
    isOnDuty: role === 'counsellor',
    workingStartMinutes: 540,
    workingEndMinutes: 1020,
  };
}

function userDatabase(uid, claims = {}) {
  return testEnvironment.authenticatedContext(uid, claims).firestore();
}

before(async () => {
  const projectId = process.env.GCLOUD_PROJECT || 'demo-mindcare';
  if (!projectId.startsWith('demo-')) {
    throw new Error('Rules tests require a demo- project ID.');
  }

  const rules = readFileSync(path.join(__dirname, '../firestore.rules'), 'utf8');
  testEnvironment = await initializeTestEnvironment({
    projectId,
    firestore: { host: '127.0.0.1', port: 8080, rules },
  });
});

beforeEach(async () => {
  await testEnvironment.clearFirestore();
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    const firestore = context.firestore();
    await setDoc(doc(firestore, 'userProfiles/student-demo'), sampleProfile());
    await setDoc(doc(firestore, 'userProfiles/other-student-demo'), sampleProfile());
    await setDoc(
      doc(firestore, 'userProfiles/counsellor-demo'),
      sampleProfile('counsellor'),
    );
    await setDoc(
      doc(firestore, 'userProfiles/disabled-student-demo'),
      sampleProfile('student', 'disabled'),
    );
    await setDoc(doc(firestore, 'accountDirectory/student-demo'), {
      fullName: 'Sample Student',
      email: 'student@mindcare.test',
      role: 'student',
      status: 'active',
    });
    await setDoc(doc(firestore, 'counsellorDirectory/counsellor-demo'), {
      displayName: 'Sample Counsellor',
      isOnDuty: true,
      status: 'active',
      workingStartMinutes: 540,
      workingEndMinutes: 1020,
    });
    await setDoc(doc(firestore, 'counsellorDirectory/disabled-counsellor-demo'), {
      displayName: 'Disabled Sample Counsellor',
      isOnDuty: false,
      status: 'disabled',
      workingStartMinutes: 540,
      workingEndMinutes: 1020,
    });
  });
});

after(async () => {
  if (testEnvironment) {
    await testEnvironment.cleanup();
  }
});

test('unauthenticated clients cannot read profiles or directories', async () => {
  const firestore = testEnvironment.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(firestore, 'userProfiles/student-demo')));
  await assertFails(
    setDoc(doc(firestore, 'userProfiles/anonymous-demo'), sampleProfile()),
  );
  await assertFails(getDocs(collection(firestore, 'accountDirectory')));
  await assertFails(getDoc(doc(firestore, 'counsellorDirectory/counsellor-demo')));
});

test('owners can read only their own profile, including disabled status', async () => {
  const firestore = userDatabase('student-demo');
  const profile = await assertSucceeds(
    getDoc(doc(firestore, 'userProfiles/student-demo')),
  );
  assert.equal(profile.data().role, 'student');
  await assertFails(getDoc(doc(firestore, 'userProfiles/other-student-demo')));
  await assertFails(getDocs(collection(firestore, 'userProfiles')));

  const disabledDatabase = userDatabase('disabled-student-demo');
  const disabledProfile = await assertSucceeds(
    getDoc(doc(disabledDatabase, 'userProfiles/disabled-student-demo')),
  );
  assert.equal(disabledProfile.data().status, 'disabled');
});

test('clients cannot create, delete, promote or enable profiles', async () => {
  const firestore = userDatabase('student-demo');
  const profile = doc(firestore, 'userProfiles/student-demo');
  await assertFails(setDoc(doc(firestore, 'userProfiles/new-demo'), sampleProfile()));
  await assertFails(deleteDoc(profile));
  await assertFails(updateDoc(profile, { role: 'counsellor' }));
  await assertFails(
    updateDoc(profile, { role: 'counsellor', notificationsEnabled: true }),
  );
  const unchangedProfile = await getDoc(profile);
  assert.equal(unchangedProfile.data().notificationsEnabled, false);
  await assertFails(updateDoc(profile, { status: 'disabled' }));
  await assertFails(updateDoc(profile, { privileged: true }));

  const disabledDatabase = userDatabase('disabled-student-demo');
  await assertFails(
    updateDoc(doc(disabledDatabase, 'userProfiles/disabled-student-demo'), {
      status: 'active',
    }),
  );
});

test('active owners can change display name and boolean preferences', async () => {
  const firestore = userDatabase('student-demo');
  const profile = doc(firestore, 'userProfiles/student-demo');
  await assertSucceeds(
    updateDoc(profile, {
      displayName: 'Updated Sample Student',
      anonymousChat: false,
      notificationsEnabled: true,
    }),
  );
  const saved = await getDoc(profile);
  assert.equal(saved.data().displayName, 'Updated Sample Student');
  assert.equal(saved.data().anonymousChat, false);
  assert.equal(saved.data().notificationsEnabled, true);

  await assertFails(updateDoc(profile, { anonymousChat: 'true' }));
  await assertFails(updateDoc(profile, { notificationsEnabled: 1 }));
  await assertFails(updateDoc(profile, { displayName: '   ' }));
  await assertFails(updateDoc(profile, { displayName: 'x'.repeat(81) }));
});

test('students cannot edit duty or working hours', async () => {
  const firestore = userDatabase('student-demo');
  const profile = doc(firestore, 'userProfiles/student-demo');
  await assertFails(updateDoc(profile, { isOnDuty: true }));
  await assertFails(updateDoc(profile, { workingStartMinutes: 600 }));
});

test('counsellors can update duty and valid working hours only', async () => {
  const firestore = userDatabase('counsellor-demo');
  const profile = doc(firestore, 'userProfiles/counsellor-demo');
  await assertSucceeds(
    updateDoc(profile, {
      isOnDuty: false,
      workingStartMinutes: 600,
      workingEndMinutes: 1080,
    }),
  );
  await assertFails(updateDoc(profile, { isOnDuty: 'yes' }));
  await assertFails(updateDoc(profile, { workingStartMinutes: -1 }));
  await assertFails(updateDoc(profile, { workingStartMinutes: 600.5 }));
  await assertFails(updateDoc(profile, { workingEndMinutes: 1441 }));
  await assertFails(updateDoc(profile, { workingEndMinutes: 600 }));
  await assertFails(updateDoc(profile, { role: 'admin' }));
});

test('disabled users cannot edit preferences or read safe directory', async () => {
  const firestore = userDatabase('disabled-student-demo');
  await assertFails(
    updateDoc(doc(firestore, 'userProfiles/disabled-student-demo'), {
      notificationsEnabled: true,
    }),
  );
  await assertFails(getDoc(doc(firestore, 'counsellorDirectory/counsellor-demo')));
});

test('active users can query only active safe counsellor records', async () => {
  const firestore = userDatabase('student-demo');
  const directory = query(
    collection(firestore, 'counsellorDirectory'),
    where('status', '==', 'active'),
  );
  const results = await assertSucceeds(getDocs(directory));
  assert.equal(results.size, 1);
  const fields = Object.keys(results.docs[0].data()).sort();
  assert.deepEqual(fields, [
    'displayName',
    'isOnDuty',
    'status',
    'workingEndMinutes',
    'workingStartMinutes',
  ]);
  await assertFails(getDocs(collection(firestore, 'counsellorDirectory')));
  await assertFails(
    getDoc(doc(firestore, 'counsellorDirectory/disabled-counsellor-demo')),
  );
  await assertFails(
    updateDoc(doc(firestore, 'counsellorDirectory/counsellor-demo'), {
      isOnDuty: false,
    }),
  );
});

test('missing profiles cannot access directory or create a role', async () => {
  const firestore = userDatabase('unprovisioned-demo');
  await assertFails(getDoc(doc(firestore, 'counsellorDirectory/counsellor-demo')));
  await assertFails(
    setDoc(doc(firestore, 'userProfiles/unprovisioned-demo'), sampleProfile()),
  );
});

test('account directory remains read-only and admin-only', async () => {
  const studentDatabase = userDatabase('student-demo');
  await assertFails(getDocs(collection(studentDatabase, 'accountDirectory')));
  await assertFails(
    updateDoc(doc(studentDatabase, 'accountDirectory/student-demo'), {
      role: 'counsellor',
    }),
  );

  const adminDatabase = userDatabase('admin-demo', { admin: true });
  const accounts = await assertSucceeds(
    getDocs(collection(adminDatabase, 'accountDirectory')),
  );
  assert.equal(accounts.size, 1);
  await assertFails(
    updateDoc(doc(adminDatabase, 'accountDirectory/student-demo'), {
      status: 'disabled',
    }),
  );
  await assertFails(getDoc(doc(adminDatabase, 'userProfiles/student-demo')));
});
