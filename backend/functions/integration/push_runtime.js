const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { deviceKeyFor, deliveryKeyFor } = require('../src/push_notifications');
const { messageKeyFor } = require('../src/risk_alerts');

const authUrl = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const functionsUrl = 'http://127.0.0.1:5001/demo-mindcare/us-central1';
const databaseName = 'projects/demo-mindcare/databases/(default)';
const firestoreUrl = `http://127.0.0.1:8080/v1/${databaseName}`;
let app;
let auth;
let firestore;
let studentToken;
let otherToken;
let counsellorToken;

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

async function sendMessage(conversationId, messageId) {
  await fetchJson(`${firestoreUrl}/documents:commit`, options(studentToken, {
    writes: [{
      update: {
        name: `${databaseName}/documents/conversations/${conversationId}/messages/${messageId}`,
        fields: {
          senderId: { stringValue: 'student-demo' },
          text: { stringValue: 'Synthetic push runtime fixture.' },
        },
      },
      updateTransforms: [{ fieldPath: 'sentAt', setToServerValue: 'REQUEST_TIME' }],
    }],
  }));
}

async function waitForPush(notificationId, expected) {
  const reference = firestore.collection('userNotifications').doc('counsellor-demo')
    .collection('items').doc(notificationId);
  for (let attempt = 0; attempt < 40; attempt += 1) {
    const snapshot = await reference.get();
    if (snapshot.exists && snapshot.data().pushStatus === expected) {
      return snapshot.data();
    }
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  throw new Error('The notification trigger did not record the expected local status.');
}

before(async () => {
  if (process.env.GCLOUD_PROJECT !== 'demo-mindcare'
    || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099'
    || process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8080') {
    throw new Error('Runtime tests require the local demo-mindcare emulators.');
  }
  app = initializeApp({ projectId: 'demo-mindcare' });
  auth = getAuth(app);
  firestore = getFirestore(app);
  [studentToken, otherToken, counsellorToken] = await Promise.all([
    signIn('student@mindcare.test'),
    signIn('other.student@mindcare.test'),
    signIn('counsellor@mindcare.test'),
  ]);
});

after(async () => {
  if (app) {
    await deleteApp(app);
  }
});

test('HTTP registration derives ownership and stale logout cannot delete a rebound installation', async () => {
  const installationId = 'SyntheticRuntimeSharedFID01';
  await callFunction('registerDevice', studentToken, { installationId, platform: 'web' });
  const reference = firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId));
  assert.equal((await reference.get()).data().uid, 'student-demo');
  const blockedRead = await fetch(`${firestoreUrl}/documents/deviceRegistrations/${reference.id}`, {
    headers: { Authorization: `Bearer ${studentToken}` },
  });
  assert.equal(blockedRead.status, 403);
  const chosenUid = await fetch(`${functionsUrl}/registerDevice`, options(studentToken, {
    data: { installationId, platform: 'web', uid: 'other-student-demo' },
  }));
  assert.equal(chosenUid.status, 400);
  await callFunction('registerDevice', otherToken, { installationId, platform: 'web' });
  assert.equal((await callFunction('unregisterDevice', studentToken, { installationId })).removed, false);
  assert.equal((await reference.get()).data().uid, 'other-student-demo');
  assert.equal((await callFunction('unregisterDevice', otherToken, { installationId })).removed, true);

  await callFunction('registerDevice', studentToken, { installationId, platform: 'web' });
  await auth.updateUser('student-demo', { disabled: true });
  await firestore.collection('userProfiles').doc('student-demo').update({ status: 'disabled' });
  try {
    const removed = await callFunction('unregisterDevice', studentToken, { installationId });
    assert.equal(removed.removed, true);
  } finally {
    await auth.updateUser('student-demo', { disabled: false });
    await firestore.collection('userProfiles').doc('student-demo').update({ status: 'active' });
  }
});

test('automatic push handling stays in the emulator and honors preferences without losing in-app records', async () => {
  const installationId = 'SyntheticRuntimeRecipientFID01';
  await callFunction('registerDevice', counsellorToken, { installationId, platform: 'web' });
  const profileReference = firestore.collection('userProfiles').doc('counsellor-demo');
  const originalProfile = await profileReference.get();
  const settingsReference = firestore.collection('pushSettings').doc('current');
  const originalSettings = await settingsReference.get();
  await settingsReference.set({ enabled: true });
  await profileReference.update({ notificationsEnabled: true });
  try {
    const opened = await callFunction('openConversation', studentToken, { counsellorId: 'counsellor-demo' });
    const conversationId = opened.conversationId;
    const firstId = `push-runtime-enabled-${Date.now()}`;
    await sendMessage(conversationId, firstId);
    const firstNotificationId = `message-${messageKeyFor(conversationId, firstId)}`;
    const emulated = await waitForPush(firstNotificationId, 'emulator');
    assert.equal(emulated.body, 'Sign in to view a support update.');
    assert.equal(emulated.isRead, false);
    const receiptId = deliveryKeyFor('counsellor-demo', firstNotificationId);
    const receipt = await firestore.collection('pushDeliveries').doc(receiptId).get();
    assert.equal(receipt.data().status, 'emulator');
    const deniedReceiptRead = await fetch(`${firestoreUrl}/documents/pushDeliveries/${receiptId}`, {
      headers: { Authorization: `Bearer ${counsellorToken}` },
    });
    assert.equal(deniedReceiptRead.status, 403);

    await profileReference.update({ notificationsEnabled: false });
    const secondId = `push-runtime-disabled-${Date.now()}`;
    await sendMessage(conversationId, secondId);
    const disabled = await waitForPush(`message-${messageKeyFor(conversationId, secondId)}`, 'disabled');
    assert.equal(disabled.isRead, false);
    assert.equal(disabled.body, 'Sign in to view a support update.');
  } finally {
    await profileReference.update({ notificationsEnabled: originalProfile.data().notificationsEnabled });
    if (originalSettings.exists) {
      await settingsReference.set(originalSettings.data());
    } else {
      await settingsReference.delete();
    }
    await callFunction('unregisterDevice', counsellorToken, { installationId });
  }
});
