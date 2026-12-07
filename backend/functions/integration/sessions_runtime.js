const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { campusDateFor, lockIdFor } = require('../src/sessions');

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
let otherStudentToken;
let counsellorToken;
let otherCounsellorToken;
let studentConversationId;
let otherConversationId;
let nonceCounter = Date.now();

function options(token, data) {
  return {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify({ data }),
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
  const response = await fetch(`${functionsUrl}/${name}`, options(token, data));
  if (!response.ok) {
    throw new Error(`Local callable failed with status ${response.status}.`);
  }
  return (await response.json()).result;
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

function requestData(conversationId, start) {
  nonceCounter += 1;
  return {
    conversationId,
    requestId: String(nonceCounter).padStart(20, 'R'),
    requestedStart: start,
    topic: 'Synthetic browser demo session request.',
    sessionMode: 'online',
  };
}

async function lockFor(start) {
  const date = campusDateFor(Timestamp.fromDate(new Date(start)));
  return firestore.collection('scheduleLocks').doc(lockIdFor('counsellor-demo', date)).get();
}

before(async () => {
  if (process.env.GCLOUD_PROJECT !== 'demo-mindcare'
    || ![authHost, firestoreHost, functionsHost].every((host) => /^127\.0\.0\.1:\d+$/.test(host ?? ''))) {
    throw new Error('Runtime tests require the local demo-mindcare emulators.');
  }
  app = initializeApp({ projectId: 'demo-mindcare' });
  firestore = getFirestore(app);
  [studentToken, otherStudentToken, counsellorToken, otherCounsellorToken] = await Promise.all([
    signIn('student@mindcare.test'),
    signIn('other.student@mindcare.test'),
    signIn('counsellor@mindcare.test'),
    signIn('other.counsellor@mindcare.test'),
  ]);
  studentConversationId = (await callFunction('openConversation', studentToken, {
    counsellorId: 'counsellor-demo',
  })).conversationId;
  otherConversationId = (await callFunction('openConversation', otherStudentToken, {
    counsellorId: 'counsellor-demo',
  })).conversationId;
});

after(async () => {
  if (app) {
    await deleteApp(app);
  }
});

test('HTTP requests persist one nonce-safe record and only the assigned counsellor can approve', async () => {
  const data = requestData(studentConversationId, futureStart(2));
  const repeated = await Promise.all([
    callFunction('requestSession', studentToken, data),
    callFunction('requestSession', studentToken, data),
  ]);
  const sessionId = repeated[0].sessionId;
  assert.equal(repeated[1].sessionId, sessionId);
  const reference = firestore.collection('sessionRequests').doc(sessionId);
  assert.equal((await reference.get()).data().status, 'requested');
  const notifications = await firestore.collection('userNotifications').doc('counsellor-demo')
    .collection('items').where('sessionId', '==', sessionId).get();
  assert.equal(notifications.size, 1);
  assert.equal(notifications.docs[0].data().type, 'session');
  assert.equal(notifications.docs[0].data().body, 'Sign in to view a support update.');
  for (const token of [studentToken, otherCounsellorToken]) {
    const blocked = await fetch(`${functionsUrl}/respondToSession`, options(token, {
      sessionId, status: 'scheduled',
    }));
    assert.equal(blocked.status, 403);
  }
  await callFunction('respondToSession', counsellorToken, {
    sessionId, status: 'scheduled', sessionMode: 'campus', meetingDetails: 'Synthetic campus room 2.',
  });
  const scheduled = (await reference.get()).data();
  assert.equal(scheduled.status, 'scheduled');
  assert.equal(scheduled.sessionMode, 'campus');
  assert.equal(scheduled.requestedMode, 'online');
  assert.equal(scheduled.meetingDetails, 'Synthetic campus room 2.');
  const studentRead = await fetch(`${firestoreUrl}/documents/sessionRequests/${sessionId}`, {
    headers: { Authorization: `Bearer ${studentToken}` },
  });
  assert.equal(studentRead.status, 200);
  assert.equal((await studentRead.json()).fields.meetingDetails.stringValue, 'Synthetic campus room 2.');
  assert.equal(scheduled.scheduledStart.toDate().toISOString(), data.requestedStart);
  await callFunction('respondToSession', counsellorToken, { sessionId, status: 'scheduled' });
  assert.equal((await reference.get()).data().revision, scheduled.revision);
  assert.equal((await callFunction('requestSession', studentToken, data)).sessionId, sessionId);
  const lock = await lockFor(data.requestedStart);
  assert.equal(lock.data().reservations[0].sessionId, sessionId);
  const privateLockRead = await fetch(`${firestoreUrl}/documents/scheduleLocks/${lock.id}`, {
    headers: { Authorization: `Bearer ${counsellorToken}` },
  });
  assert.equal(privateLockRead.status, 403);
});

test('parallel HTTP approvals prevent overlap and cancellation releases the slot for another request', async () => {
  const firstData = requestData(studentConversationId, futureStart(3));
  const secondData = requestData(otherConversationId, futureStart(3, 9, 15));
  const first = await callFunction('requestSession', studentToken, firstData);
  const second = await callFunction('requestSession', otherStudentToken, secondData);
  const responses = await Promise.all([
    fetch(`${functionsUrl}/respondToSession`, options(counsellorToken, { sessionId: first.sessionId, status: 'scheduled' })),
    fetch(`${functionsUrl}/respondToSession`, options(counsellorToken, { sessionId: second.sessionId, status: 'scheduled' })),
  ]);
  assert.deepEqual(responses.map((response) => response.status).sort(), [200, 409]);
  let winner = first;
  let loser = second;
  let winnerToken = studentToken;
  let loserToken = otherStudentToken;
  if (responses[1].status === 200) {
    winner = second;
    loser = first;
    winnerToken = otherStudentToken;
    loserToken = studentToken;
  }
  await callFunction('respondToSession', winnerToken, { sessionId: winner.sessionId, status: 'cancelled' });
  await callFunction('respondToSession', counsellorToken, { sessionId: loser.sessionId, status: 'scheduled' });
  assert.equal((await lockFor(firstData.requestedStart)).data().reservations.length, 1);
  await callFunction('respondToSession', counsellorToken, {
    sessionId: loser.sessionId, status: 'scheduled', scheduledStart: futureStart(4, 10),
  });
  assert.equal((await lockFor(firstData.requestedStart)).data().reservations.length, 0);
  assert.equal((await lockFor(futureStart(4, 10))).data().reservations[0].sessionId, loser.sessionId);
  await callFunction('respondToSession', loserToken, { sessionId: loser.sessionId, status: 'cancelled' });
  const reopen = await fetch(`${functionsUrl}/respondToSession`, options(counsellorToken, {
    sessionId: loser.sessionId, status: 'scheduled',
  }));
  assert.equal(reopen.status, 400);
  await callFunction('requestSession', studentToken, requestData(studentConversationId, futureStart(5, 11)));
});
