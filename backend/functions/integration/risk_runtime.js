const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { processMessage } = require('../src/messaging');
const { messageKeyFor } = require('../src/risk_alerts');

const authUrl = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const functionsUrl = 'http://127.0.0.1:5001/demo-mindcare/us-central1';
const databaseName = 'projects/demo-mindcare/databases/(default)';
const firestoreUrl = `http://127.0.0.1:8080/v1/${databaseName}`;
let app;
let firestore;
let studentToken;
let counsellorToken;
let otherCounsellorToken;
let conversationId;

function options(token, body) {
  return {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify(body),
  };
}

async function fetchJson(url, requestOptions) {
  const response = await fetch(url, requestOptions);
  if (!response.ok) {
    throw new Error(`Local emulator request failed with status ${response.status}.`);
  }
  return response.json();
}

async function signIn(email) {
  const response = await fetchJson(`${authUrl}/accounts:signInWithPassword?key=demo-key`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'MindCareDemo123!', returnSecureToken: true }),
  });
  assert.equal(typeof response.idToken, 'string');
  return response.idToken;
}

async function callFunction(name, token, data) {
  return (await fetchJson(`${functionsUrl}/${name}`, options(token, { data }))).result;
}

async function sendStudentMessage(messageId, text) {
  await fetchJson(`${firestoreUrl}/documents:commit`, options(studentToken, {
    writes: [{
      update: {
        name: `${databaseName}/documents/conversations/${conversationId}/messages/${messageId}`,
        fields: { senderId: { stringValue: 'student-demo' }, text: { stringValue: text } },
      },
      updateTransforms: [{ fieldPath: 'sentAt', setToServerValue: 'REQUEST_TIME' }],
    }],
  }));
}

async function waitForProcessing(messageId) {
  const key = messageKeyFor(conversationId, messageId);
  for (let attempt = 0; attempt < 40; attempt += 1) {
    const snapshot = await firestore.collection('messageProcessing').doc(key).get();
    if (snapshot.exists) {
      return { key, processing: snapshot.data() };
    }
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  throw new Error('The local message trigger did not record processing completion.');
}

before(async () => {
  if (process.env.GCLOUD_PROJECT !== 'demo-mindcare'
    || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099'
    || process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8080') {
    throw new Error('Runtime tests require the local demo-mindcare emulators.');
  }
  app = initializeApp({ projectId: 'demo-mindcare' });
  firestore = getFirestore(app);
  [studentToken, counsellorToken, otherCounsellorToken] = await Promise.all([
    signIn('student@mindcare.test'),
    signIn('counsellor@mindcare.test'),
    signIn('other.counsellor@mindcare.test'),
  ]);
  const opened = await callFunction('openConversation', studentToken, { counsellorId: 'counsellor-demo' });
  conversationId = opened.conversationId;
});

after(async () => {
  if (app) {
    await deleteApp(app);
  }
});

test('automatic message triggers produce no ordinary alert and one qualifying human-review request', async () => {
  const suffix = Date.now();
  const ordinaryId = `risk-runtime-ordinary-${suffix}`;
  await sendStudentMessage(ordinaryId, 'Ordinary synthetic runtime update.');
  const ordinary = await waitForProcessing(ordinaryId);
  assert.equal(ordinary.processing.status, 'no_match');
  assert.equal((await firestore.collection('riskAlerts').doc(ordinary.key).get()).exists, false);

  const flaggedId = `risk-runtime-flagged-${suffix}`;
  await sendStudentMessage(flaggedId, 'Synthetic runtime DEMO REVIEW fixture.');
  const flagged = await waitForProcessing(flaggedId);
  assert.equal(flagged.processing.status, 'matched');
  const reference = firestore.collection('riskAlerts').doc(flagged.key);
  const first = (await reference.get()).data();
  assert.equal(first.counsellorId, 'counsellor-demo');
  assert.equal(first.messageId, flaggedId);
  assert.equal(first.reason, 'Prototype keyword flag');
  assert.equal(first.status, 'new');
  await processMessage(conversationId, flaggedId);
  const alerts = await firestore.collection('riskAlerts').where('messageId', '==', flaggedId).get();
  assert.equal(alerts.size, 1);
  assert.equal((await reference.get()).data().createdAt.toMillis(), first.createdAt.toMillis());

  const notifications = firestore.collection('userNotifications').doc('counsellor-demo').collection('items');
  const messageNotification = (await notifications.doc(`message-${flagged.key}`).get()).data();
  const alertNotification = (await notifications.doc(`alert-${flagged.key}`).get()).data();
  assert.equal(messageNotification.body, 'Sign in to view a support update.');
  assert.equal(alertNotification.body, 'Sign in to review a support update.');
  assert.equal(alertNotification.alertId, flagged.key);
  assert.equal(alertNotification.pushStatus, 'pending');

  for (const token of [studentToken, otherCounsellorToken]) {
    const denied = await fetch(`${firestoreUrl}/documents/riskAlerts/${flagged.key}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    assert.equal(denied.status, 403);
    const reviewDenied = await fetch(`${functionsUrl}/reviewAlert`, options(token, {
      data: { alertId: flagged.key, status: 'acknowledged', reviewNote: '' },
    }));
    assert.equal(reviewDenied.status, 403);
  }
  const premature = await fetch(`${functionsUrl}/reviewAlert`, options(counsellorToken, {
    data: { alertId: flagged.key, status: 'reviewed', reviewNote: '' },
  }));
  assert.equal(premature.status, 400);
  await callFunction('reviewAlert', counsellorToken, {
    alertId: flagged.key, status: 'acknowledged', reviewNote: '',
  });
  await callFunction('reviewAlert', counsellorToken, {
    alertId: flagged.key, status: 'reviewed', reviewNote: 'Synthetic runtime human review complete.',
  });
  const retried = await callFunction('reviewAlert', counsellorToken, {
    alertId: flagged.key, status: 'reviewed', reviewNote: 'Retry must not replace the saved note.',
  });
  assert.equal(retried.updated, false);
  const reviewed = await fetchJson(`${firestoreUrl}/documents/riskAlerts/${flagged.key}`, {
    headers: { Authorization: `Bearer ${counsellorToken}` },
  });
  assert.equal(reviewed.fields.status.stringValue, 'reviewed');
  assert.equal(reviewed.fields.reviewNote.stringValue, 'Synthetic runtime human review complete.');
  assert.equal(reviewed.fields.reviewedBy.stringValue, 'counsellor-demo');

  const demoId = `risk-runtime-pending-${suffix}`;
  await sendStudentMessage(demoId, 'Synthetic demo review for the app demonstration.');
  await waitForProcessing(demoId);
});

test('a malformed emulator-trigger configuration stores a generic error and no invented alert', async () => {
  const reference = firestore.collection('riskSettings').doc('prototype');
  const original = await reference.get();
  await reference.set({ enabled: true, keywords: [null] });
  try {
    const messageId = `risk-runtime-configuration-${Date.now()}`;
    await sendStudentMessage(messageId, 'Synthetic demo review configuration fixture.');
    const result = await waitForProcessing(messageId);
    assert.equal(result.processing.status, 'configuration_error');
    assert.equal((await firestore.collection('riskAlerts').doc(result.key).get()).exists, false);
  } finally {
    await reference.set(original.data());
  }
});
