const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { processMessage } = require('../src/messaging');
const { messageKeyFor, reviewAlert } = require('../src/risk_alerts');

let app;
let auth;
let firestore;
let originalSettings;
const accountNames = ['student', 'other-student', 'counsellor', 'other-counsellor', 'admin'];
const conversationNames = ['ordinary', 'qualifying', 'ordering', 'reply', 'disabled', 'review', 'configuration'];
const settings = { enabled: true, keywords: ['demo review'], detectorVersion: 'keywords-demo-v1' };

function uidFor(name) {
  return `risk-${name}-demo`;
}

function requestFor(name, data) {
  return { auth: { uid: uidFor(name), token: { auth_time: Math.floor(Date.now() / 1000) } }, data };
}

async function conversationFor(name) {
  const reference = firestore.collection('conversations').doc(`risk-conversation-${name}`);
  await reference.set({
    studentId: uidFor('student'),
    counsellorId: uidFor('counsellor'),
    studentAlias: 'Student DEMO01',
    counsellorName: 'Synthetic Counsellor',
    lastMessage: '',
    lastSenderId: '',
    lastMessageId: '',
    lastMessageAt: new Timestamp(1000, 0),
    studentReadAt: null,
    counsellorReadAt: null,
  });
  return reference;
}

async function addMessage(conversation, messageId, sender, text, seconds = 2000) {
  await conversation.collection('messages').doc(messageId).set({
    senderId: uidFor(sender), text, sentAt: new Timestamp(seconds, 0),
  });
}

async function notificationsFor(name, conversationId) {
  return firestore.collection('userNotifications').doc(uidFor(name)).collection('items')
    .where('conversationId', '==', conversationId).get();
}

async function cleanup() {
  for (const name of conversationNames) {
    const conversationId = `risk-conversation-${name}`;
    await firestore.recursiveDelete(firestore.collection('conversations').doc(conversationId));
    for (const collectionName of ['riskAlerts', 'messageProcessing']) {
      const records = await firestore.collection(collectionName)
        .where('conversationId', '==', conversationId).get();
      for (const record of records.docs) {
        await record.ref.delete();
      }
    }
  }
  for (const name of accountNames) {
    const uid = uidFor(name);
    await firestore.collection('userProfiles').doc(uid).delete();
    await firestore.recursiveDelete(firestore.collection('userNotifications').doc(uid));
    try {
      await auth.deleteUser(uid);
    } catch (error) {
      if (error.code !== 'auth/user-not-found') {
        throw error;
      }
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
  originalSettings = await firestore.collection('riskSettings').doc('prototype').get();
  await cleanup();
  for (const name of accountNames) {
    await auth.createUser({ uid: uidFor(name), email: `risk.${name}@mindcare.test`, password: 'MindCareDemo123!' });
    let role = 'student';
    if (name.includes('counsellor')) {
      role = 'counsellor';
    }
    await firestore.collection('userProfiles').doc(uidFor(name)).set({
      displayName: `Synthetic ${name}`,
      role,
      status: 'active',
      anonymousChat: true,
      notificationsEnabled: false,
      isOnDuty: role === 'counsellor',
      workingStartMinutes: 540,
      workingEndMinutes: 1020,
    });
  }
  await auth.setCustomUserClaims(uidFor('admin'), { admin: true });
  await firestore.collection('riskSettings').doc('prototype').set(settings);
});

after(async () => {
  if (app) {
    await cleanup();
    const reference = firestore.collection('riskSettings').doc('prototype');
    if (originalSettings.exists) {
      await reference.set(originalSettings.data());
    } else {
      await reference.delete();
    }
    await deleteApp(app);
  }
});

test('ordinary student messages create a generic notification and no risk alert', async () => {
  const conversation = await conversationFor('ordinary');
  await addMessage(conversation, 'ordinary-message', 'student', 'Ordinary synthetic class update.');
  await processMessage(conversation.id, 'ordinary-message');
  const key = messageKeyFor(conversation.id, 'ordinary-message');
  assert.equal((await firestore.collection('riskAlerts').doc(key).get()).exists, false);
  const marker = (await firestore.collection('messageProcessing').doc(key).get()).data();
  assert.equal(marker.status, 'no_match');
  const notifications = await notificationsFor('counsellor', conversation.id);
  assert.equal(notifications.size, 1);
  const notification = notifications.docs[0].data();
  assert.equal(notification.type, 'message');
  assert.equal(notification.alertId, null);
  assert.equal(notification.body, 'Sign in to view a support update.');
  assert.equal(notification.pushStatus, 'pending');
});

test('a qualifying student message creates one assigned alert and two generic notifications on retry', async () => {
  const conversation = await conversationFor('qualifying');
  await addMessage(conversation, 'qualifying-message', 'student', 'Synthetic DEMO REVIEW fixture.');
  await Promise.all([
    processMessage(conversation.id, 'qualifying-message'),
    processMessage(conversation.id, 'qualifying-message'),
  ]);
  const key = messageKeyFor(conversation.id, 'qualifying-message');
  const reference = firestore.collection('riskAlerts').doc(key);
  const first = (await reference.get()).data();
  assert.equal(first.counsellorId, uidFor('counsellor'));
  assert.equal(first.messageId, 'qualifying-message');
  assert.equal(first.studentAlias, 'Student DEMO01');
  assert.equal(first.reason, 'Prototype keyword flag');
  assert.equal(first.status, 'new');
  assert.equal(first.detectorVersion, 'keywords-demo-v1');
  assert.equal(first.acknowledgedAt, null);
  assert.equal(first.reviewedAt, null);
  const alerts = await firestore.collection('riskAlerts').where('conversationId', '==', conversation.id).get();
  assert.equal(alerts.size, 1);
  await processMessage(conversation.id, 'qualifying-message');
  assert.equal((await reference.get()).data().createdAt.toMillis(), first.createdAt.toMillis());
  const notifications = await notificationsFor('counsellor', conversation.id);
  assert.equal(notifications.size, 2);
  assert.deepEqual(notifications.docs.map((record) => record.data().type).sort(), ['alert', 'message']);
  assert.equal((await notificationsFor('other-counsellor', conversation.id)).size, 0);
});

test('an older qualifying message still gets a flag without replacing the newer preview', async () => {
  const conversation = await conversationFor('ordering');
  await addMessage(conversation, 'newer-message', 'student', 'Newer ordinary fixture.', 3000);
  await addMessage(conversation, 'older-message', 'student', 'Earlier demo review fixture.', 2000);
  await processMessage(conversation.id, 'newer-message');
  assert.equal((await processMessage(conversation.id, 'older-message')).updated, false);
  assert.equal((await conversation.get()).data().lastMessageId, 'newer-message');
  const alert = await firestore.collection('riskAlerts')
    .doc(messageKeyFor(conversation.id, 'older-message')).get();
  assert.equal(alert.exists, true);
});

test('counsellor replies are not classified as student risk messages', async () => {
  const conversation = await conversationFor('reply');
  await addMessage(conversation, 'counsellor-message', 'counsellor', 'Synthetic demo review reply.');
  await processMessage(conversation.id, 'counsellor-message');
  const key = messageKeyFor(conversation.id, 'counsellor-message');
  assert.equal((await firestore.collection('riskAlerts').doc(key).get()).exists, false);
  assert.equal((await firestore.collection('messageProcessing').doc(key).get()).data().status, 'not_applicable');
  assert.equal((await notificationsFor('student', conversation.id)).size, 1);
});

test('an accepted message keeps its flag when the counsellor is disabled before processing', async () => {
  const conversation = await conversationFor('disabled');
  await addMessage(conversation, 'accepted-message', 'student', 'Synthetic demo review fixture.');
  await auth.updateUser(uidFor('counsellor'), { disabled: true });
  await firestore.collection('userProfiles').doc(uidFor('counsellor')).update({ status: 'disabled' });
  try {
    await processMessage(conversation.id, 'accepted-message');
    const alertId = messageKeyFor(conversation.id, 'accepted-message');
    assert.equal((await firestore.collection('riskAlerts').doc(alertId).get()).exists, true);
    await assert.rejects(reviewAlert(requestFor('counsellor', {
      alertId, status: 'acknowledged', reviewNote: '',
    })), { code: 'permission-denied' });
  } finally {
    await auth.updateUser(uidFor('counsellor'), { disabled: false });
    await firestore.collection('userProfiles').doc(uidFor('counsellor')).update({ status: 'active' });
  }
});

test('assigned human review moves forward and retries preserve reviewer notes and timestamps', async () => {
  const conversation = await conversationFor('review');
  await addMessage(conversation, 'review-message', 'student', 'Synthetic demo review fixture.');
  await processMessage(conversation.id, 'review-message');
  const alertId = messageKeyFor(conversation.id, 'review-message');
  for (const name of ['student', 'other-counsellor', 'admin']) {
    await assert.rejects(reviewAlert(requestFor(name, {
      alertId, status: 'acknowledged', reviewNote: '',
    })), { code: 'permission-denied' });
  }
  await assert.rejects(reviewAlert(requestFor('counsellor', {
    alertId, status: 'reviewed', reviewNote: '',
  })), { code: 'failed-precondition' });
  await assert.rejects(reviewAlert(requestFor('counsellor', {
    alertId, status: 'acknowledged', reviewNote: 'x'.repeat(2001),
  })), { code: 'invalid-argument' });
  const reference = firestore.collection('riskAlerts').doc(alertId);
  await reviewAlert(requestFor('counsellor', {
    alertId, status: 'acknowledged', reviewNote: 'Synthetic acknowledgement.',
  }));
  const acknowledged = (await reference.get()).data();
  assert.equal(acknowledged.acknowledgedBy, uidFor('counsellor'));
  await reviewAlert(requestFor('counsellor', {
    alertId, status: 'acknowledged', reviewNote: 'A retry must not replace this note.',
  }));
  assert.equal((await reference.get()).data().reviewNote, 'Synthetic acknowledgement.');
  await reviewAlert(requestFor('counsellor', {
    alertId, status: 'reviewed', reviewNote: 'Synthetic review complete.',
  }));
  const reviewed = (await reference.get()).data();
  assert.equal(reviewed.status, 'reviewed');
  assert.equal(reviewed.reviewedBy, uidFor('counsellor'));
  assert.equal(reviewed.acknowledgedAt.toMillis(), acknowledged.acknowledgedAt.toMillis());
  await reviewAlert(requestFor('counsellor', {
    alertId, status: 'reviewed', reviewNote: 'Another retry note.',
  }));
  const repeated = (await reference.get()).data();
  assert.equal(repeated.reviewNote, 'Synthetic review complete.');
  assert.equal(repeated.reviewedAt.toMillis(), reviewed.reviewedAt.toMillis());
  await assert.rejects(reviewAlert(requestFor('counsellor', {
    alertId, status: 'acknowledged', reviewNote: '',
  })), { code: 'failed-precondition' });
});

test('malformed configuration records a generic status without a flag or private preview', async () => {
  await firestore.collection('riskSettings').doc('prototype').set({ enabled: true, keywords: [null] });
  const conversation = await conversationFor('configuration');
  await addMessage(conversation, 'configuration-message', 'student', 'Synthetic demo review fixture.');
  await processMessage(conversation.id, 'configuration-message');
  const key = messageKeyFor(conversation.id, 'configuration-message');
  const marker = (await firestore.collection('messageProcessing').doc(key).get()).data();
  assert.equal(marker.status, 'configuration_error');
  assert.deepEqual(Object.keys(marker).sort(), [
    'conversationId', 'detectorVersion', 'messageId', 'processedAt', 'status',
  ]);
  assert.equal((await firestore.collection('riskAlerts').doc(key).get()).exists, false);
  assert.equal((await notificationsFor('counsellor', conversation.id)).size, 1);
  await firestore.collection('riskSettings').doc('prototype').set(settings);
  await processMessage(conversation.id, 'configuration-message');
  assert.equal((await firestore.collection('riskAlerts').doc(key).get()).exists, false);
  assert.equal((await notificationsFor('counsellor', conversation.id)).size, 1);
});
