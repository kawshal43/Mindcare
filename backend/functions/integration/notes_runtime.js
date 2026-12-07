const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;
const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST ?? '127.0.0.1:5001';
const authUrl = 'http://' + authHost + '/identitytoolkit.googleapis.com/v1';
const functionsUrl = 'http://' + functionsHost + '/demo-mindcare/us-central1';
const databaseName = 'projects/demo-mindcare/databases/(default)';
const firestoreUrl = `http://${firestoreHost}/v1/${databaseName}`;
let app;
let firestore;
let studentToken;
let counsellorToken;
let otherCounsellorToken;
let adminToken;
let primarySession;

function options(token, body) {
  return {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify(body),
  };
}

async function signIn(email) {
  const response = await fetch(`${authUrl}/accounts:signInWithPassword?key=demo-key`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'MindCareDemo123!', returnSecureToken: true }),
  });
  assert.equal(response.status, 200);
  return (await response.json()).idToken;
}

async function callFunction(name, token, data) {
  const response = await fetch(`${functionsUrl}/${name}`, options(token, { data }));
  if (!response.ok) {
    throw new Error(`Local callable failed with status ${response.status}.`);
  }
  return (await response.json()).result;
}

function noteWrite(sessionId, summary, overrides = {}) {
  return {
    update: {
      name: `${databaseName}/documents/sessionNotes/${sessionId}`,
      fields: {
        sessionId: { stringValue: sessionId },
        counsellorId: { stringValue: 'counsellor-demo' },
        summary: { stringValue: summary },
        ...overrides,
      },
    },
    updateTransforms: [{ fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME' }],
  };
}

async function saveNote(sessionId, summary, overrides = {}) {
  return fetch(`${firestoreUrl}/documents:commit`, options(counsellorToken, {
    writes: [noteWrite(sessionId, summary, overrides)],
  }));
}

async function getNote(token, sessionId) {
  return fetch(`${firestoreUrl}/documents/sessionNotes/${sessionId}`, {
    headers: { Authorization: `Bearer ${token}` },
  });
}

function futureStart() {
  const campusNow = new Date(Date.now() + 330 * 60 * 1000);
  let campusMs = Date.UTC(campusNow.getUTCFullYear(), campusNow.getUTCMonth(), campusNow.getUTCDate() + 42, 10);
  while ([0, 6].includes(new Date(campusMs).getUTCDay())) {
    campusMs += 24 * 60 * 60 * 1000;
  }
  return new Date(campusMs - 330 * 60 * 1000).toISOString();
}

before(async () => {
  if (process.env.GCLOUD_PROJECT !== 'demo-mindcare'
    || ![authHost, firestoreHost, functionsHost].every((host) => /^127\.0\.0\.1:\d+$/.test(host ?? ''))) {
    throw new Error('Runtime tests require the local demo-mindcare emulators.');
  }
  app = initializeApp({ projectId: 'demo-mindcare' });
  firestore = getFirestore(app);
  [studentToken, counsellorToken, otherCounsellorToken, adminToken] = await Promise.all([
    signIn('student@mindcare.test'),
    signIn('counsellor@mindcare.test'),
    signIn('other.counsellor@mindcare.test'),
    signIn('admin@mindcare.test'),
  ]);
  const sessions = await firestore.collection('sessionRequests').where('studentId', '==', 'student-demo').get();
  primarySession = sessions.docs.find((record) => record.data().status === 'scheduled'
    && record.data().counsellorId === 'counsellor-demo');
  assert.ok(primarySession, 'Run the sessions runtime suite first to provide its scheduled demo session.');
});

after(async () => {
  if (app) {
    await deleteApp(app);
  }
});

test('actual client note saves persist while student, other counsellor and admin access stays denied', async () => {
  const sessionId = primarySession.id;
  assert.equal((await saveNote(sessionId, 'Synthetic session note.\nDemo follow-up.')).status, 200);
  const savedResponse = await getNote(counsellorToken, sessionId);
  assert.equal(savedResponse.status, 200);
  const saved = await savedResponse.json();
  assert.equal(saved.fields.summary.stringValue, 'Synthetic session note.\nDemo follow-up.');
  assert.deepEqual(Object.keys(saved.fields).sort(), ['counsellorId', 'sessionId', 'summary', 'updatedAt']);
  assert.equal((await saveNote(sessionId, 'Updated synthetic session note.')).status, 200);
  assert.equal((await saveNote(sessionId, 'Updated synthetic session note.', {
    followUpPlan: { stringValue: 'Synthetic private next steps.' },
  })).status, 200);
  const withFollowUp = await (await getNote(counsellorToken, sessionId)).json();
  assert.equal(withFollowUp.fields.followUpPlan.stringValue, 'Synthetic private next steps.');
  for (const token of [studentToken, otherCounsellorToken, adminToken]) {
    assert.equal((await getNote(token, sessionId)).status, 403);
  }
  const list = await fetch(`${firestoreUrl}/documents/sessionNotes`, {
    headers: { Authorization: `Bearer ${counsellorToken}` },
  });
  assert.equal(list.status, 403);
  const deletion = await fetch(`${firestoreUrl}/documents/sessionNotes/${sessionId}`, {
    method: 'DELETE', headers: { Authorization: `Bearer ${counsellorToken}` },
  });
  assert.equal(deletion.status, 403);
  assert.equal((await saveNote(sessionId, '   ')).status, 403);
  assert.equal((await saveNote(sessionId, 'Invalid follow-up fixture.', {
    followUpPlan: { integerValue: '1' },
  })).status, 403);
  assert.equal((await saveNote(sessionId, 'Forged owner fixture.', {
    counsellorId: { stringValue: 'other-counsellor-demo' },
  })).status, 403);
  const unchanged = await (await getNote(counsellorToken, sessionId)).json();
  assert.equal(unchanged.fields.summary.stringValue, 'Updated synthetic session note.');
  assert.equal(unchanged.fields.followUpPlan.stringValue, 'Synthetic private next steps.');
});

test('actual cancellation keeps an existing note readable and rejects later edits or new notes', async () => {
  const data = primarySession.data();
  const requested = await callFunction('requestSession', studentToken, {
    conversationId: data.conversationId,
    requestId: String(Date.now()).padStart(20, 'N'),
    requestedStart: futureStart(),
    topic: 'Synthetic cancelled-note fixture.',
  });
  await callFunction('respondToSession', counsellorToken, { sessionId: requested.sessionId, status: 'scheduled' });
  assert.equal((await saveNote(requested.sessionId, 'Synthetic note retained after cancellation.')).status, 200);
  await callFunction('respondToSession', studentToken, { sessionId: requested.sessionId, status: 'cancelled' });
  const retained = await getNote(counsellorToken, requested.sessionId);
  assert.equal(retained.status, 200);
  assert.equal((await retained.json()).fields.summary.stringValue, 'Synthetic note retained after cancellation.');
  assert.equal((await saveNote(requested.sessionId, 'A late replacement must fail.')).status, 403);

  const emptyCancelled = await callFunction('requestSession', studentToken, {
    conversationId: data.conversationId,
    requestId: String(Date.now()).padStart(20, 'C'),
    requestedStart: futureStart(),
    topic: 'Synthetic empty cancelled-note fixture.',
  });
  await callFunction('respondToSession', studentToken, { sessionId: emptyCancelled.sessionId, status: 'cancelled' });
  assert.equal((await saveNote(emptyCancelled.sessionId, 'A new cancelled-session note must fail.')).status, 403);
});
