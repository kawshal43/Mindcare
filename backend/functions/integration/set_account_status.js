const assert = require('node:assert/strict');
const { setTimeout: wait } = require('node:timers/promises');
const { test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { setAccountStatus } = require('../src/set_account_status');

const projectId = 'demo-mindcare-status';
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;
const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST ?? '127.0.0.1:5001';
const password = 'SyntheticPassword9!';

async function signIn(email) {
  const response = await fetch(
    'http://' + authHost + '/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo',
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
      signal: AbortSignal.timeout(15000),
    },
  );
  return { status: response.status, body: await response.json() };
}

test('manages account status in the local Firebase emulators', { timeout: 120000 }, async (t) => {
  for (const host of [authHost, firestoreHost, functionsHost]) {
    assert.match(host ?? '', /^127\.0\.0\.1:\d+$/);
  }
  const app = initializeApp({ projectId });
  t.after(() => deleteApp(app));
  const auth = getAuth(app);
  const firestore = getFirestore(app);
  const admin = await auth.createUser({ email: 'admin@example.com', password });
  const student = await auth.createUser({ email: 'student@example.com', password });
  const otherAdmin = await auth.createUser({ email: 'other-admin@example.com', password });
  await auth.setCustomUserClaims(admin.uid, { admin: true });
  await auth.setCustomUserClaims(otherAdmin.uid, { admin: true });
  const document = firestore.collection('accountDirectory').doc(student.uid);
  const lock = firestore.collection('accountStatusLocks').doc(student.uid);
  const profile = firestore.collection('userProfiles').doc(student.uid);
  await profile.set({ role: 'student', status: 'active', displayName: 'Test Student' });
  await firestore.collection('counsellorDirectory').doc('test-directory-entry').set({ status: 'active' });
  const readProtectedDirectory = (token) => fetch(
    'http://' + firestoreHost + '/v1/projects/' + projectId +
      '/databases/(default)/documents/counsellorDirectory/test-directory-entry',
    { headers: { Authorization: 'Bearer ' + token }, signal: AbortSignal.timeout(15000) },
  );
  for (const user of [student, otherAdmin]) {
    await firestore.collection('accountDirectory').doc(user.uid).set({
      email: user.email,
      fullName: 'Synthetic user',
      role: 'student',
      status: 'active',
      createdAt: Timestamp.now(),
    });
  }
  const adminSession = await signIn(admin.email);
  const studentSession = await signIn(student.email);
  assert.equal(adminSession.status, 200);
  assert.equal(studentSession.status, 200);
  const adminToken = await auth.verifyIdToken(adminSession.body.idToken);
  const studentToken = await auth.verifyIdToken(studentSession.body.idToken);
  const caller = { uid: admin.uid, token: adminToken };
  const update = (status, uid = student.uid) => setAccountStatus({
    auth: caller, data: { uid, status },
  }, auth, firestore);

  await t.test('blocks missing or ordinary sessions and protects admin accounts', async () => {
    const data = { uid: student.uid, status: 'disabled' };
    await assert.rejects(setAccountStatus({ data }, auth, firestore), { code: 'unauthenticated' });
    await assert.rejects(
      setAccountStatus({ auth: { uid: student.uid, token: studentToken }, data }, auth, firestore),
      { code: 'permission-denied' },
    );
    await assert.rejects(update('disabled', admin.uid), { code: 'permission-denied' });
    await assert.rejects(update('disabled', otherAdmin.uid), { code: 'permission-denied' });
    assert.equal((await auth.getUser(otherAdmin.uid)).disabled, false);
  });

  await t.test('rejects conflicting operations and can recover an expired lock', async () => {
    await lock.set({ operationId: 'test-operation', expiresAt: Timestamp.fromMillis(Date.now() + 120000) });
    await assert.rejects(update('disabled'), { code: 'aborted' });
    assert.equal((await auth.getUser(student.uid)).disabled, false);
    await lock.update({ expiresAt: Timestamp.fromMillis(Date.now() - 1000) });
    assert.deepEqual(await update('active'), { uid: student.uid, status: 'active' });
    assert.equal((await lock.get()).exists, false);
  });

  await t.test('disables sign-in and synchronizes the directory on repeated requests', async () => {
    assert.equal((await readProtectedDirectory(studentSession.body.idToken)).status, 200);
    await wait(1100);
    const response = await fetch(
      'http://' + functionsHost + '/' + projectId + '/asia-south1/setAccountStatus',
      {
        method: 'POST',
        headers: {
          Authorization: 'Bearer ' + adminSession.body.idToken,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ data: { uid: student.uid, status: 'disabled' } }),
        signal: AbortSignal.timeout(30000),
      },
    );
    const body = await response.json();
    assert.equal(response.status, 200, JSON.stringify(body));
    assert.deepEqual(body.result, { uid: student.uid, status: 'disabled' });
    assert.deepEqual(await update('disabled'), { uid: student.uid, status: 'disabled' });
    assert.equal((await auth.getUser(student.uid)).disabled, true);
    assert.equal((await document.get()).data().status, 'disabled');
    assert.equal((await profile.get()).data().status, 'disabled');
    assert.equal((await readProtectedDirectory(studentSession.body.idToken)).status, 403);
    assert.equal((await signIn(student.email)).body.error?.message, 'USER_DISABLED');
    await assert.rejects(auth.verifyIdToken(studentSession.body.idToken, true), {
      code: 'auth/user-disabled',
    });
  });

  await t.test('re-enables sign-in while keeping the previous session revoked', async () => {
    assert.deepEqual(await update('active'), { uid: student.uid, status: 'active' });
    assert.equal((await auth.getUser(student.uid)).disabled, false);
    assert.equal((await document.get()).data().status, 'active');
    assert.equal((await profile.get()).data().status, 'active');
    const newSession = await signIn(student.email);
    assert.equal(newSession.status, 200);
    assert.equal((await readProtectedDirectory(newSession.body.idToken)).status, 200);
    await assert.rejects(auth.verifyIdToken(studentSession.body.idToken, true), {
      code: 'auth/id-token-revoked',
    });
  });

  await t.test('rejects an old token after the caller loses admin access', async () => {
    await auth.setCustomUserClaims(admin.uid, {});
    await assert.rejects(update('disabled'), { code: 'permission-denied' });
    assert.equal((await auth.getUser(student.uid)).disabled, false);
  });
});
