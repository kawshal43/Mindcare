const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');

const projectId = 'demo-mindcare-counsellor';
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;
const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST ?? '127.0.0.1:5001';
const fixture = {
  fullName: 'Test Counsellor',
  email: 'counsellor@example.com',
  password: 'SyntheticPassword9!',
};

function isLocal(host) {
  return /^127\.0\.0\.1:\d+$/.test(host ?? '');
}

async function signIn(email) {
  const response = await fetch(
    'http://' + authHost + '/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo',
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: fixture.password, returnSecureToken: true }),
    },
  );
  assert.equal(response.status, 200);
  return (await response.json()).idToken;
}

async function callCreate(data, token) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) {
    headers.Authorization = 'Bearer ' + token;
  }
  const response = await fetch(
    'http://' + functionsHost + '/' + projectId + '/asia-south1/createCounsellor',
    {
      method: 'POST',
      headers,
      body: JSON.stringify({ data }),
      signal: AbortSignal.timeout(60000),
    },
  );
  return { status: response.status, body: await response.json() };
}

test('provisions counsellors through the local Firebase emulators', { timeout: 120000 }, async (t) => {
  assert.ok(isLocal(authHost) && isLocal(firestoreHost) && isLocal(functionsHost));
  const app = initializeApp({ projectId });
  t.after(() => deleteApp(app));
  const auth = getAuth(app);
  const firestore = getFirestore(app);
  const admin = await auth.createUser({ email: 'admin@example.com', password: fixture.password });
  await auth.setCustomUserClaims(admin.uid, { admin: true });
  const ordinary = await auth.createUser({ email: 'student@example.com', password: fixture.password });
  const adminToken = await signIn(admin.email);
  const ordinaryToken = await signIn(ordinary.email);

  await t.test('rejects signed-out callers, ordinary users, and invalid details', async () => {
    assert.equal((await callCreate(fixture)).status, 401);
    assert.equal((await callCreate(fixture, ordinaryToken)).status, 403);
    assert.equal((await callCreate({ ...fixture, email: 'invalid' }, adminToken)).status, 400);
    assert.equal((await callCreate({ ...fixture, fullName: 'a'.repeat(81) }, adminToken)).status, 400);
    assert.equal((await firestore.collection('accountDirectory').get()).size, 0);
    assert.equal((await firestore.collection('userProfiles').get()).size, 0);
  });

  await t.test('concurrent and repeated requests create one Auth user and one directory entry', async () => {
    const results = await Promise.all([
      callCreate(fixture, adminToken),
      callCreate({ ...fixture, email: ' COUNSELLOR@EXAMPLE.COM ' }, adminToken),
    ]);
    for (const response of results) {
      assert.equal(response.status, 200, JSON.stringify(response.body));
    }
    assert.equal(results.filter(({ body }) => body.result.created).length, 1);
    const user = await auth.getUserByEmail(fixture.email);
    assert.ok(results.every(({ body }) => body.result.uid === user.uid));
    const directory = firestore.collection('accountDirectory');
    assert.equal((await directory.get()).size, 1);
    const record = (await directory.doc(user.uid).get()).data();
    assert.deepEqual(Object.keys(record).sort(), ['createdAt', 'email', 'fullName', 'role', 'status']);
    assert.equal(record.email, fixture.email);
    assert.equal(record.fullName, fixture.fullName);
    assert.equal(record.role, 'counsellor');
    assert.equal(record.status, 'active');
    assert.equal(typeof record.createdAt.toDate, 'function');

    const profile = firestore.collection('userProfiles').doc(user.uid);
    assert.equal((await firestore.collection('userProfiles').get()).size, 1);
    assert.deepEqual((await profile.get()).data(), {
      displayName: fixture.fullName,
      role: 'counsellor',
      status: 'active',
      authValidAfterSeconds: Math.floor(Date.parse(user.tokensValidAfterTime) / 1000),
      anonymousChat: true,
      notificationsEnabled: false,
      isOnDuty: false,
      workingStartMinutes: 540,
      workingEndMinutes: 1020,
    });
    await signIn(fixture.email);

    const studentPickerRecord = firestore.collection('counsellorDirectory').doc(user.uid);
    for (let attempt = 0; attempt < 40; attempt++) {
      if ((await studentPickerRecord.get()).exists) {
        break;
      }
      await new Promise((resolve) => setTimeout(resolve, 250));
    }
    assert.equal((await studentPickerRecord.get()).data()?.status, 'active');

    await profile.update({ notificationsEnabled: true, status: 'disabled' });
    await auth.updateUser(user.uid, { disabled: true });
    await directory.doc(user.uid).update({ status: 'disabled' });
    const retry = await callCreate({ ...fixture, password: 'DifferentPassword9!' }, adminToken);
    assert.deepEqual(retry.body.result, { uid: user.uid, created: false });
    assert.equal((await auth.getUser(user.uid)).disabled, true);
    assert.equal((await directory.doc(user.uid).get()).data().status, 'disabled');
    assert.equal((await profile.get()).data().notificationsEnabled, true);
    assert.equal((await profile.get()).data().status, 'disabled');
  });

  await t.test('completes the directory write after Auth succeeds on an earlier attempt', async () => {
    const account = { ...fixture, email: 'recovery@example.com' };
    const uid = 'counsellor-' + createHash('sha256').update(account.email).digest('hex');
    await auth.createUser({
      uid, email: account.email, password: account.password, displayName: account.fullName,
    });
    const response = await callCreate({ ...account, password: 'DifferentPassword9!' }, adminToken);
    assert.deepEqual(response.body.result, { uid, created: true });
    const directory = firestore.collection('accountDirectory').doc(uid);
    const profile = firestore.collection('userProfiles').doc(uid);
    assert.equal((await directory.get()).data().role, 'counsellor');
    assert.equal((await profile.get()).data().role, 'counsellor');
    await signIn(account.email);

    // Older provisioning wrote only the admin directory entry.
    await profile.delete();
    const repair = await callCreate(account, adminToken);
    assert.deepEqual(repair.body.result, { uid, created: true });
    assert.equal((await profile.get()).data().role, 'counsellor');

    await profile.update({ role: 'student' });
    assert.equal((await callCreate(account, adminToken)).status, 400);
    assert.equal((await profile.get()).data().role, 'student');
  });

  await t.test('recovered counsellor profiles retain Auth revocation and do not lower an existing cutoff', async () => {
    const account = { ...fixture, email: 'cutoff-recovery@example.com' };
    const uid = 'counsellor-' + createHash('sha256').update(account.email).digest('hex');
    await auth.createUser({ uid, email: account.email, password: account.password, displayName: account.fullName });
    const oldToken = await signIn(account.email);
    await new Promise((resolve) => setTimeout(resolve, 1300));
    await auth.revokeRefreshTokens(uid);
    assert.equal((await callCreate(account, adminToken)).status, 200);
    const cutoff = Math.floor(Date.parse((await auth.getUser(uid)).tokensValidAfterTime) / 1000);
    const profile = firestore.collection('userProfiles').doc(uid);
    assert.equal((await profile.get()).data().authValidAfterSeconds, cutoff);
    const conversation = firestore.collection('conversations').doc('cutoff-recovery');
    await conversation.set({ counsellorId: uid, studentId: ordinary.uid });
    async function readConversation(token) {
      return fetch(`http://${firestoreHost}/v1/projects/${projectId}/databases/(default)/documents/conversations/${conversation.id}`, {
        headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(15000),
      });
    }
    assert.equal((await readConversation(oldToken)).status, 403);
    assert.equal((await readConversation(await signIn(account.email))).status, 200);
    await profile.update({ authValidAfterSeconds: cutoff + 10 });
    assert.equal((await callCreate(account, adminToken)).status, 200);
    assert.equal((await profile.get()).data().authValidAfterSeconds, cutoff + 10);
  });

  await t.test('preserves an existing non-counsellor email and rejects a stale admin claim', async () => {
    assert.equal((await callCreate({ ...fixture, email: ordinary.email }, adminToken)).status, 409);
    assert.equal((await auth.getUserByEmail(ordinary.email)).uid, ordinary.uid);
    await auth.setCustomUserClaims(admin.uid, {});
    assert.equal((await callCreate(fixture, adminToken)).status, 403);
  });
});
