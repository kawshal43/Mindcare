const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { conversationIdFor, openConversation } = require('../src/messaging');
const { campusDateFor, lockIdFor, requestSession, respondToSession } = require('../src/sessions');

let app;
let auth;
let firestore;
let studentConversationId;
let otherConversationId;
let requestCounter = 0;
const accountNames = ['student', 'other-student', 'counsellor', 'other-counsellor'];

function uidFor(name) {
  return `session-${name}-demo`;
}

function requestFor(name, data) {
  return { auth: { uid: uidFor(name), token: { auth_time: Math.floor(Date.now() / 1000) } }, data };
}

function futureStart(weeksAhead, hour = 9, minute = 0) {
  const campusNow = new Date(Date.now() + 330 * 60 * 1000);
  let campusMs = Date.UTC(campusNow.getUTCFullYear(), campusNow.getUTCMonth(),
    campusNow.getUTCDate() + weeksAhead * 7, hour, minute);
  while ([0, 6].includes(new Date(campusMs).getUTCDay())) {
    campusMs += 24 * 60 * 60 * 1000;
  }
  return new Date(campusMs - 330 * 60 * 1000).toISOString();
}

function newRequest(start, name = 'student', topic = 'Synthetic session topic') {
  requestCounter += 1;
  let conversationId = studentConversationId;
  if (name === 'other-student') {
    conversationId = otherConversationId;
  }
  return requestFor(name, {
    conversationId,
    requestId: String(requestCounter).padStart(20, '0'),
    requestedStart: start,
    topic,
  });
}

async function lockFor(start) {
  const date = campusDateFor(Timestamp.fromDate(new Date(start)));
  return firestore.collection('scheduleLocks').doc(lockIdFor(uidFor('counsellor'), date)).get();
}

async function cleanup() {
  for (const name of ['student', 'other-student']) {
    const records = await firestore.collection('sessionRequests').where('studentId', '==', uidFor(name)).get();
    for (const record of records.docs) {
      await record.ref.delete();
    }
    for (const counsellor of ['counsellor', 'other-counsellor']) {
      await firestore.collection('conversations').doc(conversationIdFor(uidFor(name), uidFor(counsellor))).delete();
    }
  }
  for (const name of ['counsellor', 'other-counsellor']) {
    const locks = await firestore.collection('scheduleLocks').where('counsellorId', '==', uidFor(name)).get();
    for (const lock of locks.docs) {
      await lock.ref.delete();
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
  await cleanup();
  for (const name of accountNames) {
    await auth.createUser({ uid: uidFor(name), email: `session.${name}@mindcare.test`, password: 'MindCareDemo123!' });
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
  studentConversationId = (await openConversation(requestFor('student', {
    counsellorId: uidFor('counsellor'),
  }))).conversationId;
  otherConversationId = (await openConversation(requestFor('other-student', {
    counsellorId: uidFor('counsellor'),
  }))).conversationId;
});

after(async () => {
  if (app) {
    await cleanup();
    await deleteApp(app);
  }
});

test('meeting changes retain request identity and send generic updates without private instructions', async () => {
  const request = newRequest(futureStart(12));
  request.data.sessionMode = 'online';
  const { sessionId } = await requestSession(request);
  const reference = firestore.collection('sessionRequests').doc(sessionId);
  await respondToSession(requestFor('counsellor', {
    sessionId, status: 'scheduled', sessionMode: 'campus', meetingDetails: '  Synthetic room 2  ',
  }));
  const first = (await reference.get()).data();
  assert.equal(first.requestedMode, 'online');
  assert.equal(first.sessionMode, 'campus');
  assert.equal(first.meetingDetails, 'Synthetic room 2');
  assert.equal((await requestSession(request)).sessionId, sessionId);
  await assert.rejects(requestSession({ ...request, data: { ...request.data, sessionMode: 'campus' } }), { code: 'invalid-argument' });
  await respondToSession(requestFor('counsellor', { sessionId, status: 'scheduled' }));
  assert.equal((await reference.get()).data().revision, first.revision);
  await respondToSession(requestFor('counsellor', { sessionId, status: 'scheduled', meetingDetails: 'Synthetic room 3' }));
  assert.equal((await reference.get()).data().revision, first.revision + 1);
  const updates = await firestore.collection('userNotifications').doc(uidFor('student')).collection('items')
    .where('sessionId', '==', sessionId).get();
  assert.equal(updates.size, 2);
  for (const update of updates.docs) {
    assert.equal(update.data().meetingDetails, undefined);
    assert.equal(update.data().body, 'Sign in to view a support update.');
  }
  await assert.rejects(respondToSession(requestFor('student', {
    sessionId, status: 'scheduled', sessionMode: 'online',
  })), { code: 'permission-denied' });
  await respondToSession(requestFor('student', { sessionId, status: 'cancelled' }));
});

test('request nonce retries create one record and one generic notification without changing payload', async () => {
  const request = newRequest(futureStart(1), 'student', '  Synthetic topic  ');
  const results = await Promise.all([requestSession(request), requestSession(request)]);
  assert.equal(results[0].sessionId, results[1].sessionId);
  const reference = firestore.collection('sessionRequests').doc(results[0].sessionId);
  const first = (await reference.get()).data();
  assert.equal(first.status, 'requested');
  assert.equal(first.topic, 'Synthetic topic');
  assert.equal(first.durationMinutes, 30);
  assert.equal(first.scheduledStart, null);
  assert.match(first.studentAlias, /^Student [A-F0-9]{6}$/);
  await requestSession(request);
  assert.equal((await reference.get()).data().createdAt.toMillis(), first.createdAt.toMillis());
  await assert.rejects(requestSession({ ...request, data: { ...request.data, topic: 'Changed topic' } }), {
    code: 'invalid-argument',
  });
  const notifications = await firestore.collection('userNotifications').doc(uidFor('counsellor'))
    .collection('items').where('sessionId', '==', reference.id).get();
  assert.equal(notifications.size, 1);
  assert.equal(notifications.docs[0].data().type, 'session');
  assert.equal(notifications.docs[0].data().body, 'Sign in to view a support update.');
});

test('unchanged historical request retries return their record before fresh time or duty checks', async () => {
  const request = newRequest(futureStart(2));
  const result = await requestSession(request);
  const reference = firestore.collection('sessionRequests').doc(result.sessionId);
  const historicalStart = new Date(Date.now() - 24 * 60 * 60 * 1000);
  historicalStart.setUTCSeconds(0, 0);
  await reference.update({ requestedStart: Timestamp.fromDate(historicalStart) });
  const profile = firestore.collection('userProfiles').doc(uidFor('counsellor'));
  await profile.update({ isOnDuty: false });
  try {
    const retry = await requestSession({ ...request, data: {
      ...request.data, requestedStart: historicalStart.toISOString(),
    } });
    assert.equal(retry.sessionId, result.sessionId);
  } finally {
    await profile.update({ isOnDuty: true });
  }
});

test('requests enforce ownership, availability, valid times and bounded request details', async () => {
  const request = newRequest(futureStart(3));
  await assert.rejects(requestSession(requestFor('other-student', request.data)), { code: 'permission-denied' });
  await assert.rejects(requestSession(requestFor('counsellor', request.data)), { code: 'permission-denied' });
  await assert.rejects(requestSession({ ...request, data: { ...request.data, requestId: 'short' } }), { code: 'invalid-argument' });
  await assert.rejects(requestSession({ ...request, data: { ...request.data, topic: 'x'.repeat(201) } }), { code: 'invalid-argument' });
  await assert.rejects(requestSession({ ...request, data: { ...request.data, durationMinutes: 5 } }), { code: 'invalid-argument' });
  await assert.rejects(requestSession(newRequest(futureStart(3, 8, 30))), { code: 'failed-precondition' });
  const profile = firestore.collection('userProfiles').doc(uidFor('counsellor'));
  await profile.update({ isOnDuty: false });
  await assert.rejects(requestSession(request), { code: 'failed-precondition' });
  await profile.update({ isOnDuty: true });
  await auth.updateUser(uidFor('counsellor'), { disabled: true });
  try {
    await assert.rejects(requestSession(request), { code: 'failed-precondition' });
  } finally {
    await auth.updateUser(uidFor('counsellor'), { disabled: false });
  }
});

test('parallel approvals for different overlapping starts reserve exactly one interval', async () => {
  const first = await requestSession(newRequest(futureStart(4, 9, 0)));
  const second = await requestSession(newRequest(futureStart(4, 9, 15), 'other-student'));
  const results = await Promise.allSettled([
    respondToSession(requestFor('counsellor', { sessionId: first.sessionId, status: 'scheduled' })),
    respondToSession(requestFor('counsellor', { sessionId: second.sessionId, status: 'scheduled' })),
  ]);
  assert.equal(results.filter((result) => result.status === 'fulfilled').length, 1);
  const rejected = results.find((result) => result.status === 'rejected');
  assert.equal(rejected.reason.code, 'already-exists');
  const reservations = (await lockFor(futureStart(4))).data().reservations;
  assert.equal(reservations.length, 1);
  assert.equal(reservations[0].end.toMillis() - reservations[0].start.toMillis(), 30 * 60 * 1000);
});

test('student cancellation releases a reservation and adjacent intervals may both be approved', async () => {
  const first = await requestSession(newRequest(futureStart(5)));
  const second = await requestSession(newRequest(futureStart(5), 'other-student'));
  await respondToSession(requestFor('counsellor', { sessionId: first.sessionId, status: 'scheduled' }));
  await assert.rejects(respondToSession(requestFor('other-student', { sessionId: first.sessionId, status: 'cancelled' })), {
    code: 'permission-denied',
  });
  await assert.rejects(respondToSession(requestFor('counsellor', { sessionId: second.sessionId, status: 'scheduled' })), {
    code: 'already-exists',
  });
  await respondToSession(requestFor('student', { sessionId: first.sessionId, status: 'cancelled' }));
  await respondToSession(requestFor('counsellor', { sessionId: second.sessionId, status: 'scheduled' }));
  const adjacent = await requestSession(newRequest(futureStart(5, 9, 30)));
  await respondToSession(requestFor('counsellor', { sessionId: adjacent.sessionId, status: 'scheduled' }));
  assert.equal((await lockFor(futureStart(5))).data().reservations.length, 2);
  await assert.rejects(respondToSession(requestFor('counsellor', { sessionId: first.sessionId, status: 'scheduled' })), {
    code: 'failed-precondition',
  });
});

test('conflicting reschedules keep the old reservation and successful day changes move it atomically', async () => {
  const first = await requestSession(newRequest(futureStart(6)));
  const second = await requestSession(newRequest(futureStart(6, 10), 'other-student'));
  await respondToSession(requestFor('counsellor', { sessionId: first.sessionId, status: 'scheduled' }));
  await respondToSession(requestFor('counsellor', { sessionId: second.sessionId, status: 'scheduled' }));
  await assert.rejects(respondToSession(requestFor('counsellor', {
    sessionId: first.sessionId, status: 'scheduled', scheduledStart: futureStart(6, 9, 45),
  })), { code: 'already-exists' });
  let saved = (await firestore.collection('sessionRequests').doc(first.sessionId).get()).data();
  assert.equal(saved.scheduledStart.toDate().toISOString(), futureStart(6));
  assert.equal((await lockFor(futureStart(6))).data().reservations.length, 2);
  await respondToSession(requestFor('counsellor', {
    sessionId: first.sessionId, status: 'scheduled', scheduledStart: futureStart(7, 11),
  }));
  assert.equal((await lockFor(futureStart(6))).data().reservations.length, 1);
  assert.equal((await lockFor(futureStart(7))).data().reservations[0].sessionId, first.sessionId);
  await respondToSession(requestFor('student', { sessionId: first.sessionId, status: 'cancelled' }));
  assert.equal((await lockFor(futureStart(7))).data().reservations.length, 0);
});

test('same-state retries preserve revisions and notifications while terminal states cannot reopen', async () => {
  const pending = await requestSession(newRequest(futureStart(8)));
  await assert.rejects(respondToSession(requestFor('student', { sessionId: pending.sessionId, status: 'scheduled' })), {
    code: 'permission-denied',
  });
  await assert.rejects(respondToSession(requestFor('other-counsellor', { sessionId: pending.sessionId, status: 'declined' })), {
    code: 'permission-denied',
  });
  await respondToSession(requestFor('counsellor', { sessionId: pending.sessionId, status: 'declined' }));
  const reference = firestore.collection('sessionRequests').doc(pending.sessionId);
  const first = (await reference.get()).data();
  await respondToSession(requestFor('counsellor', { sessionId: pending.sessionId, status: 'declined' }));
  assert.equal((await reference.get()).data().revision, first.revision);
  await assert.rejects(respondToSession(requestFor('counsellor', { sessionId: pending.sessionId, status: 'scheduled' })), {
    code: 'failed-precondition',
  });

  const scheduled = await requestSession(newRequest(futureStart(9)));
  await respondToSession(requestFor('counsellor', { sessionId: scheduled.sessionId, status: 'scheduled' }));
  const scheduledReference = firestore.collection('sessionRequests').doc(scheduled.sessionId);
  const historicalStart = new Date(Date.now() - 24 * 60 * 60 * 1000);
  historicalStart.setUTCSeconds(0, 0);
  await scheduledReference.update({ scheduledStart: Timestamp.fromDate(historicalStart) });
  const revision = (await scheduledReference.get()).data().revision;
  await respondToSession(requestFor('counsellor', {
    sessionId: scheduled.sessionId, status: 'scheduled', scheduledStart: historicalStart.toISOString(),
  }));
  assert.equal((await scheduledReference.get()).data().revision, revision);
});

test('approval rechecks the other Auth account and the parent conversation participants', async () => {
  const pending = await requestSession(newRequest(futureStart(10)));
  await auth.updateUser(uidFor('student'), { disabled: true });
  try {
    await assert.rejects(respondToSession(requestFor('counsellor', { sessionId: pending.sessionId, status: 'scheduled' })), {
      code: 'failed-precondition',
    });
  } finally {
    await auth.updateUser(uidFor('student'), { disabled: false });
  }
  const conversation = firestore.collection('conversations').doc(studentConversationId);
  await conversation.update({ counsellorId: uidFor('other-counsellor') });
  try {
    await assert.rejects(respondToSession(requestFor('counsellor', { sessionId: pending.sessionId, status: 'scheduled' })), {
      code: 'failed-precondition',
    });
  } finally {
    await conversation.update({ counsellorId: uidFor('counsellor') });
  }
});
