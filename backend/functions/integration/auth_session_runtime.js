const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { setTimeout: wait } = require('node:timers/promises');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { deviceKeyFor } = require('../src/push_notifications');

const project = process.env.GCLOUD_PROJECT;
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;
const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST;
const suffix = `${process.pid}-${Date.now()}`;
const studentUid = `session-cutoff-student-${suffix}`;
const adminUid = `session-cutoff-admin-${suffix}`;
const studentEmail = `${studentUid}@mindcare.test`;
const adminEmail = `${adminUid}@mindcare.test`;
const password = 'SyntheticSession123!';
const installationId = `SyntheticSessionCutoffFID${suffix}`;
let app;
let auth;
let firestore;
let profile;
let adminToken;

async function authRequest(method, data) {
  return fetch(`http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:${method}?key=demo`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data), signal: AbortSignal.timeout(15000),
  });
}

async function signIn(email, currentPassword = password) {
  const response = await authRequest('signInWithPassword', { email, password: currentPassword, returnSecureToken: true });
  assert.equal(response.status, 200);
  return (await response.json()).idToken;
}

async function callable(name, token, data, region = 'us-central1') {
  return fetch(`http://${functionsHost}/${project}/${region}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify({ data }), signal: AbortSignal.timeout(30000),
  });
}

async function journalRead(token) {
  return fetch(`http://${firestoreHost}/v1/projects/${project}/databases/(default)/documents/userProfiles/${studentUid}/journals/session-fixture`, {
    headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(15000),
  });
}

before(async () => {
  assert.match(project ?? '', /^demo-/);
  for (const host of [authHost, firestoreHost, functionsHost]) assert.match(host ?? '', /^127\.0\.0\.1:\d+$/);
  app = initializeApp({ projectId: project });
  auth = getAuth(app);
  firestore = getFirestore(app);
  await auth.createUser({ uid: studentUid, email: studentEmail, password });
  await auth.createUser({ uid: adminUid, email: adminEmail, password });
  await auth.setCustomUserClaims(adminUid, { admin: true });
  profile = firestore.collection('userProfiles').doc(studentUid);
  await profile.set({ displayName: 'Synthetic session student', role: 'student', status: 'active',
    anonymousChat: true, notificationsEnabled: false, isOnDuty: false, workingStartMinutes: 540, workingEndMinutes: 1020 });
  await firestore.collection('accountDirectory').doc(studentUid).set({ fullName: 'Synthetic session student', email: studentEmail,
    role: 'student', status: 'active', createdAt: Timestamp.now() });
  await profile.collection('journals').doc('session-fixture').set({ title: 'Synthetic session fixture', body: 'Synthetic record',
    mood: -1, createdAt: Timestamp.now(), updatedAt: Timestamp.now() });
  adminToken = await signIn(adminEmail);
});

after(async () => {
  if (app) {
    await firestore.recursiveDelete(profile);
    await firestore.collection('accountDirectory').doc(studentUid).delete();
    await firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId)).delete();
    for (const uid of [studentUid, adminUid]) {
      await auth.deleteUser(uid).catch((error) => { if (error.code !== 'auth/user-not-found') throw error; });
    }
    await deleteApp(app);
  }
});

test('disable then re-enable denies the old token in clinical HTTP, Firestore and device cleanup', async () => {
  const oldToken = await signIn(studentEmail);
  assert.equal((await journalRead(oldToken)).status, 200);
  await wait(1300);
  assert.equal((await callable('setAccountStatus', adminToken, { uid: studentUid, status: 'disabled' }, 'asia-south1')).status, 200);
  assert.equal((await callable('saveDailyMood', oldToken, { score: 3 })).status, 403);
  assert.equal((await journalRead(oldToken)).status, 403);
  assert.equal((await callable('setAccountStatus', adminToken, { uid: studentUid, status: 'active' }, 'asia-south1')).status, 200);
  await assert.rejects(auth.verifyIdToken(oldToken, true), { code: 'auth/id-token-revoked' });
  const cutoff = Math.floor(Date.parse((await auth.getUser(studentUid)).tokensValidAfterTime) / 1000);
  assert.equal((await profile.get()).data().authValidAfterSeconds, cutoff);
  assert.equal((await callable('saveDailyMood', oldToken, { score: 3 })).status, 401);
  assert.equal((await callable('completeStudentProfile', oldToken, { displayName: 'Rejected old session' })).status, 401);
  assert.equal((await journalRead(oldToken)).status, 403);
  const freshToken = await signIn(studentEmail);
  await auth.verifyIdToken(freshToken, true);
  assert.equal((await callable('saveDailyMood', freshToken, { score: 4 })).status, 200);
  assert.equal((await journalRead(freshToken)).status, 200);
  assert.equal((await callable('registerDevice', freshToken, { installationId, platform: 'web' })).status, 200);
  assert.equal((await callable('unregisterDevice', oldToken, { installationId })).status, 401);
  assert.equal((await firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId)).get()).exists, true);
  assert.equal((await callable('unregisterDevice', freshToken, { installationId })).status, 200);

  assert.equal((await callable('setAccountStatus', adminToken, { uid: studentUid, status: 'active' }, 'asia-south1')).status, 200);
  assert.equal((await profile.get()).data().authValidAfterSeconds, cutoff);
  await profile.update({ authValidAfterSeconds: cutoff + 60 });
  assert.equal((await callable('setAccountStatus', adminToken, { uid: studentUid, status: 'active' }, 'asia-south1')).status, 200);
  assert.equal((await profile.get()).data().authValidAfterSeconds, cutoff + 60);
  await profile.update({ authValidAfterSeconds: cutoff });
});

test('a disabled owner can remove a registration while its Auth session is still unrevoked', async () => {
  const token = await signIn(studentEmail);
  assert.equal((await callable('registerDevice', token, { installationId, platform: 'web' })).status, 200);
  await auth.updateUser(studentUid, { disabled: true });
  await profile.update({ status: 'disabled' });
  try {
    const response = await callable('unregisterDevice', token, { installationId });
    assert.equal(response.status, 200);
    assert.equal((await response.json()).result.removed, true);
  } finally {
    await auth.updateUser(studentUid, { disabled: false });
    await profile.update({ status: 'active' });
  }
});

test('password changes reject old clinical tokens and fresh sign-in or reauthentication works', async (t) => {
  const oldToken = await signIn(studentEmail);
  await wait(1300);
  const newPassword = 'SyntheticSession456!';
  const changed = await authRequest('update', { idToken: oldToken, password: newPassword, returnSecureToken: true });
  assert.equal(changed.status, 200);
  const updateToken = (await changed.json()).idToken;
  await assert.rejects(auth.verifyIdToken(oldToken, true), { code: 'auth/id-token-revoked' });
  assert.equal((await callable('saveDailyMood', oldToken, { score: 3 })).status, 401);
  let updateTokenIsCurrent = true;
  try { await auth.verifyIdToken(updateToken, true); }
  catch (error) { assert.equal(error.code, 'auth/id-token-revoked'); updateTokenIsCurrent = false; }
  assert.equal((await callable('saveDailyMood', updateToken, { score: 3 })).status, updateTokenIsCurrent ? 200 : 401);
  t.diagnostic(`Password-update response token is current: ${updateTokenIsCurrent}.`);
  const reauthenticatedToken = await signIn(studentEmail, newPassword);
  await auth.verifyIdToken(reauthenticatedToken, true);
  assert.equal((await callable('saveDailyMood', reauthenticatedToken, { score: 4 })).status, 200);
});
