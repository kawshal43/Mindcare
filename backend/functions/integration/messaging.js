const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const {
  conversationIdFor,
  openConversation,
  markConversationRead,
  processMessage,
  syncCounsellorDirectory,
} = require('../src/messaging');

let app;
let auth;
let firestore;
let conversationId;
const accountNames = [
  'student', 'other-student', 'disabled-student', 'profile-disabled-student',
  'counsellor', 'other-counsellor', 'disabled-counsellor', 'admin',
];

function uidFor(name) {
  return `messaging-${name}-demo`;
}

function requestFor(name, data) {
  return { auth: { uid: uidFor(name), token: { auth_time: Math.floor(Date.now() / 1000) } }, data };
}

function profileFor(name) {
  let role = 'student';
  if (name.includes('counsellor')) {
    role = 'counsellor';
  }
  let status = 'active';
  if (name === 'profile-disabled-student') {
    status = 'disabled';
  }
  return {
    displayName: `Synthetic ${name} name`,
    role,
    status,
    anonymousChat: true,
    notificationsEnabled: false,
    isOnDuty: role === 'counsellor',
    workingStartMinutes: 540,
    workingEndMinutes: 1020,
  };
}

async function cleanup() {
  for (const student of ['student', 'other-student', 'disabled-student', 'profile-disabled-student', 'admin']) {
    for (const counsellor of ['counsellor', 'other-counsellor', 'disabled-counsellor']) {
      const id = conversationIdFor(uidFor(student), uidFor(counsellor));
      await firestore.recursiveDelete(firestore.collection('conversations').doc(id));
      for (const collectionName of ['riskAlerts', 'messageProcessing']) {
        const records = await firestore.collection(collectionName).where('conversationId', '==', id).get();
        for (const record of records.docs) {
          await record.ref.delete();
        }
      }
    }
  }
  for (const name of accountNames) {
    const uid = uidFor(name);
    await firestore.collection('userProfiles').doc(uid).delete();
    await firestore.collection('counsellorDirectory').doc(uid).delete();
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
  await cleanup();
  for (const name of accountNames) {
    await auth.createUser({
      uid: uidFor(name),
      email: `messaging.${name}@mindcare.test`,
      password: 'MindCareDemo123!',
      disabled: name === 'disabled-student' || name === 'disabled-counsellor',
    });
    await firestore.collection('userProfiles').doc(uidFor(name)).set(profileFor(name));
  }
  await auth.setCustomUserClaims(uidFor('admin'), { admin: true });
});

after(async () => {
  if (app) {
    await cleanup();
    await deleteApp(app);
  }
});

test('opening and retrying a pair creates one persistent anonymous conversation', async () => {
  const request = requestFor('student', { counsellorId: uidFor('counsellor') });
  const results = await Promise.all([openConversation(request), openConversation(request)]);
  conversationId = results[0].conversationId;
  assert.equal(results[1].conversationId, conversationId);
  assert.match(conversationId, /^[a-f0-9]{64}$/);
  const repeated = await openConversation(request);
  assert.equal(repeated.conversationId, conversationId);

  const inbox = await firestore.collection('conversations')
    .where('studentId', '==', uidFor('student')).get();
  assert.equal(inbox.size, 1);
  const conversation = inbox.docs[0].data();
  assert.match(conversation.studentAlias, /^Student [A-F0-9]{6}$/);
  assert.notEqual(conversation.studentAlias, profileFor('student').displayName);
  assert.equal(conversation.counsellorName, profileFor('counsellor').displayName);
  assert.equal(conversation.lastMessage, '');
  assert.equal(conversation.studentReadAt, null);
  assert.equal(conversation.counsellorReadAt, null);
});

test('opening requires the right role, active profiles and active Auth accounts', async () => {
  for (const name of ['counsellor', 'disabled-student', 'profile-disabled-student', 'admin']) {
    await assert.rejects(
      openConversation(requestFor(name, { counsellorId: uidFor('other-counsellor') })),
      { code: 'permission-denied' },
    );
  }
  await assert.rejects(
    openConversation(requestFor('student', { counsellorId: uidFor('disabled-counsellor') })),
    { code: 'failed-precondition' },
  );
  await assert.rejects(
    openConversation(requestFor('student', { counsellorId: uidFor('other-student') })),
    { code: 'failed-precondition' },
  );
  await assert.rejects(
    openConversation(requestFor('student', { counsellorId: '../another/path' })),
    { code: 'invalid-argument' },
  );
});

test('identity preference affects new conversations without rewriting existing aliases', async () => {
  const reference = firestore.collection('conversations').doc(conversationId);
  const original = (await reference.get()).data().studentAlias;
  await firestore.collection('userProfiles').doc(uidFor('student')).update({ anonymousChat: false });
  await openConversation(requestFor('student', { counsellorId: uidFor('counsellor') }));
  assert.equal((await reference.get()).data().studentAlias, original);

  const other = await openConversation(requestFor('student', {
    counsellorId: uidFor('other-counsellor'),
  }));
  const namedConversation = await firestore.collection('conversations').doc(other.conversationId).get();
  assert.equal(namedConversation.data().studentAlias, profileFor('student').displayName);
  await firestore.collection('userProfiles').doc(uidFor('student')).update({ anonymousChat: true });
});

test('message processing persists history and ignores older, duplicate and lower tie-break events', async () => {
  const reference = firestore.collection('conversations').doc(conversationId);
  const previous = (await reference.get()).data().lastMessageAt;
  const olderAt = new Timestamp(previous.seconds + 1, 0);
  const newerAt = new Timestamp(previous.seconds + 2, 0);
  const fullMessage = 'Synthetic sample text. '.repeat(10);
  await reference.collection('messages').doc('ordering-old').set({
    senderId: uidFor('student'), text: 'Older synthetic message', sentAt: olderAt,
  });
  await reference.collection('messages').doc('ordering-new').set({
    senderId: uidFor('counsellor'), text: fullMessage, sentAt: newerAt,
  });
  assert.equal((await processMessage(conversationId, 'ordering-new')).updated, true);
  assert.equal((await processMessage(conversationId, 'ordering-old')).updated, false);
  assert.equal((await processMessage(conversationId, 'ordering-new')).updated, false);
  assert.equal((await reference.get()).data().lastMessage, fullMessage.slice(0, 160));
  assert.equal((await reference.collection('messages').doc('ordering-new').get()).data().text, fullMessage);

  await reference.collection('messages').doc('a-ordering').set({
    senderId: uidFor('student'), text: 'Lower tie-break sample', sentAt: newerAt,
  });
  assert.equal((await processMessage(conversationId, 'a-ordering')).updated, false);
  await reference.collection('messages').doc('zz-ordering').set({
    senderId: uidFor('counsellor'), text: 'Latest synthetic reply', sentAt: newerAt,
  });
  assert.equal((await processMessage(conversationId, 'zz-ordering')).updated, true);
  const saved = (await reference.get()).data();
  assert.equal(saved.lastMessageId, 'zz-ordering');
  assert.equal(saved.lastMessage, 'Latest synthetic reply');
  assert.equal((await reference.collection('messages').get()).size, 4);
});

test('read markers verify membership and advance only to a stored message timestamp', async () => {
  const reference = firestore.collection('conversations').doc(conversationId);
  await markConversationRead(requestFor('student', { conversationId, messageId: 'ordering-old' }));
  await markConversationRead(requestFor('student', { conversationId, messageId: 'zz-ordering' }));
  const oldRetry = await markConversationRead(requestFor('student', {
    conversationId, messageId: 'ordering-old',
  }));
  assert.equal(oldRetry.updated, false);
  const latestMessage = (await reference.collection('messages').doc('zz-ordering').get()).data();
  const saved = (await reference.get()).data();
  assert.equal(saved.studentReadAt.toMillis(), latestMessage.sentAt.toMillis());
  assert.equal(saved.counsellorReadAt, null);

  await assert.rejects(markConversationRead(requestFor('other-student', { conversationId })), {
    code: 'permission-denied',
  });
  await assert.rejects(markConversationRead(requestFor('student', {
    conversationId, messageId: 'not-in-this-conversation',
  })), { code: 'not-found' });
  await markConversationRead(requestFor('counsellor', { conversationId }));
  const bothRead = (await reference.get()).data();
  assert.equal(bothRead.counsellorReadAt.toMillis(), latestMessage.sentAt.toMillis());
});

test('marking a lagging inbox read does not consume a newer unprocessed message', async () => {
  const reference = firestore.collection('conversations').doc(conversationId);
  const previous = (await reference.get()).data();
  const incomingAt = new Timestamp(previous.lastMessageAt.seconds + 1, 0);
  await reference.collection('messages').doc('incoming-after-read').set({
    senderId: uidFor('counsellor'), text: 'New unread synthetic reply', sentAt: incomingAt,
  });
  await markConversationRead(requestFor('student', { conversationId }));
  await processMessage(conversationId, 'incoming-after-read');
  const saved = (await reference.get()).data();
  assert.equal(saved.studentReadAt.toMillis(), previous.lastMessageAt.toMillis());
  assert.ok(saved.lastMessageAt.toMillis() > saved.studentReadAt.toMillis());
});

test('directory sync uses current profile values and publishes only approved fields', async () => {
  const uid = uidFor('counsellor');
  const profileReference = firestore.collection('userProfiles').doc(uid);
  const directoryReference = firestore.collection('counsellorDirectory').doc(uid);
  await profileReference.update({
    displayName: 'Updated Synthetic Counsellor',
    isOnDuty: true,
    workingStartMinutes: 600,
    workingEndMinutes: 1080,
  });
  await syncCounsellorDirectory(uid);
  const directory = (await directoryReference.get()).data();
  assert.deepEqual(directory, {
    displayName: 'Updated Synthetic Counsellor',
    status: 'active',
    isOnDuty: true,
    workingStartMinutes: 600,
    workingEndMinutes: 1080,
  });

  await profileReference.update({ status: 'disabled' });
  await syncCounsellorDirectory(uid);
  const disabled = (await directoryReference.get()).data();
  assert.equal(disabled.status, 'disabled');
  assert.equal(disabled.isOnDuty, false);
  await syncCounsellorDirectory(uid);
  assert.equal((await directoryReference.get()).data().status, 'disabled');
  await profileReference.delete();
  await syncCounsellorDirectory(uid);
  assert.equal((await directoryReference.get()).exists, false);
});
