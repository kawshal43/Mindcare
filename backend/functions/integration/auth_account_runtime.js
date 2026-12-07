const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

const projectId = 'demo-mindcare';
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const originalEmail = 'account.runtime@mindcare.test';
const newEmail = 'account.runtime.changed@mindcare.test';
const uid = 'account-runtime-demo';
const originalPassword = 'SyntheticAccount123!';
const newPassword = 'SyntheticAccount456!';
let app;
let auth;

async function authRequest(method, data) {
  return fetch(`http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:${method}?key=demo-key`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data),
    signal: AbortSignal.timeout(15000),
  });
}

async function signIn(email, password) {
  const response = await authRequest('signInWithPassword', { email, password, returnSecureToken: true });
  assert.equal(response.status, 200);
  return (await response.json()).idToken;
}

async function actionCode(type) {
  const response = await fetch(`http://${authHost}/emulator/v1/projects/${projectId}/oobCodes`);
  assert.equal(response.status, 200);
  const codes = (await response.json()).oobCodes;
  const matching = codes.filter((code) => code.requestType === type
    && (code.email === originalEmail || code.email === newEmail));
  assert.ok(matching.length > 0, 'The local Auth emulator must expose its synthetic action code.');
  return matching[matching.length - 1].oobCode;
}

before(async () => {
  if (process.env.GCLOUD_PROJECT !== projectId || !/^127\.0\.0\.1:\d+$/.test(authHost ?? '')) {
    throw new Error('Account runtime tests require the local demo-mindcare Auth emulator.');
  }
  app = initializeApp({ projectId });
  auth = getAuth(app);
  await auth.deleteUser(uid).catch((error) => {
    if (error.code !== 'auth/user-not-found') throw error;
  });
  await auth.createUser({ uid, email: originalEmail, password: originalPassword, emailVerified: true });
  await auth.setCustomUserClaims(uid, { admin: true });
});

after(async () => {
  if (auth) await auth.deleteUser(uid);
  if (app) await deleteApp(app);
});

test('local reset action changes the password and preserves the account identity', async () => {
  assert.equal((await authRequest('sendOobCode', {
    requestType: 'PASSWORD_RESET', email: originalEmail,
  })).status, 200);
  const oobCode = await actionCode('PASSWORD_RESET');
  assert.equal((await authRequest('resetPassword', { oobCode, newPassword })).status, 200);
  assert.equal((await authRequest('signInWithPassword', {
    email: originalEmail, password: originalPassword, returnSecureToken: true,
  })).status, 400);
  const token = await signIn(originalEmail, newPassword);
  assert.equal((await auth.verifyIdToken(token)).uid, uid);
});

test('new email stays pending until its action code is applied and keeps the admin claim', async () => {
  const idToken = await signIn(originalEmail, newPassword);
  assert.equal((await authRequest('sendOobCode', {
    requestType: 'VERIFY_AND_CHANGE_EMAIL', idToken, newEmail,
  })).status, 200);
  assert.equal((await auth.getUser(uid)).email, originalEmail);
  const oobCode = await actionCode('VERIFY_AND_CHANGE_EMAIL');
  assert.equal((await authRequest('update', { oobCode })).status, 200);
  const updatedToken = await signIn(newEmail, newPassword);
  const updated = await auth.verifyIdToken(updatedToken);
  assert.equal(updated.uid, uid);
  assert.equal(updated.admin, true);
  assert.equal((await auth.getUser(uid)).email, newEmail);
});
