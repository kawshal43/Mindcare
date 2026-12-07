const assert = require('node:assert/strict');
const { test } = require('node:test');
const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');

const project = process.env.GCLOUD_PROJECT ?? 'demo-mindcare-mood';
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;
const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST;
const password = 'SyntheticPassword9!';
const fixtureUid = `mood-runtime-${process.pid}-${Date.now()}`;
const fixtureEmail = `${fixtureUid}@mindcare.test`;

test('daily mood validates the student and replaces the same campus day', { timeout: 120000 }, async (t) => {
  assert.match(project, /^demo-/);
  for (const host of [authHost, firestoreHost, functionsHost]) {
    assert.match(host ?? '', /^127\.0\.0\.1:\d+$/);
  }
  const app = initializeApp({ projectId: project });
  const auth = getAuth(app);
  const firestore = getFirestore(app);
  const profile = firestore.collection('userProfiles').doc(fixtureUid);
  t.after(async () => {
    try {
      await firestore.recursiveDelete(profile);
      await auth.deleteUser(fixtureUid).catch((error) => {
        if (error.code !== 'auth/user-not-found') throw error;
      });
    } finally {
      await deleteApp(app);
    }
  });
  await auth.createUser({ uid: fixtureUid, email: fixtureEmail, password });
  await profile.set({ role: 'student', status: 'active' });
  const session = await fetch(
    'http://' + authHost + '/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo',
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: fixtureEmail, password, returnSecureToken: true }),
    },
  );
  assert.equal(session.status, 200);
  const { idToken } = await session.json();
  function save(data) {
    return fetch('http://' + functionsHost + '/' + project + '/us-central1/saveDailyMood', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + idToken },
      body: JSON.stringify({ data }),
      signal: AbortSignal.timeout(90000),
    });
  }
  assert.equal((await save({ score: 0 })).status, 400);
  const first = await save({ score: 4, reflection: 'Synthetic record' });
  assert.equal(first.status, 200);
  const { day } = (await first.json()).result;
  const second = await save({ score: 1 });
  assert.equal(second.status, 200);
  assert.equal((await second.json()).result.day, day);
  const entries = await profile.collection('dailyMoods').get();
  assert.equal(entries.size, 1);
  assert.equal(entries.docs[0].id, day);
  assert.equal(entries.docs[0].data().score, 1);
  assert.equal(entries.docs[0].data().reflection, '');
  await profile.update({ status: 'disabled' });
  assert.equal((await save({ score: 4 })).status, 403);
});
