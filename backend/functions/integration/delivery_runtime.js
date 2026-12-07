const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { setTimeout: wait } = require('node:timers/promises');
const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { messageKeyFor } = require('../src/risk_alerts');

const projectId = 'demo-mindcare-delivery';
const authUrl = 'http://127.0.0.1:9199/identitytoolkit.googleapis.com/v1';
const functionsUrl = `http://127.0.0.1:5101/${projectId}`;
const databaseName = `projects/${projectId}/databases/(default)`;
const firestoreUrl = `http://127.0.0.1:8180/v1/${databaseName}`;
const password = 'SyntheticDelivery123!';
const suffix = Date.now();
const studentEmail = `delivery.student.${suffix}@mindcare.test`;
const counsellorEmail = `delivery.counsellor.${suffix}@mindcare.test`;
let app;
let auth;
let firestore;
let adminToken;
let studentToken;
let counsellorToken;
let studentId;
let counsellorId;
let conversationId;

async function authRequest(action, data) {
  return fetch(`${authUrl}/accounts:${action}?key=demo-key`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data), signal: AbortSignal.timeout(20000),
  });
}

async function signIn(email, suppliedPassword = password) {
  const response = await authRequest('signInWithPassword', {
    email, password: suppliedPassword, returnSecureToken: true,
  });
  assert.equal(response.status, 200, 'Synthetic account must sign in.');
  return (await response.json()).idToken;
}

async function call(name, token, data, region = 'us-central1') {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  return fetch(`${functionsUrl}/${region}/${name}`, {
    method: 'POST', headers, body: JSON.stringify({ data }), signal: AbortSignal.timeout(90000),
  });
}

async function successfulCall(name, token, data, region) {
  const response = await call(name, token, data, region);
  assert.equal(response.status, 200, `${name} must accept this authorized request.`);
  return (await response.json()).result;
}

async function read(token, recordPath) {
  return fetch(`${firestoreUrl}/documents/${recordPath}`, {
    headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(20000),
  });
}

async function write(token, recordPath, fields, timestampFields = []) {
  return fetch(`${firestoreUrl}/documents:commit`, {
    method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify({ writes: [{
      update: { name: `${databaseName}/documents/${recordPath}`, fields },
      updateTransforms: timestampFields.map((fieldPath) => ({ fieldPath, setToServerValue: 'REQUEST_TIME' })),
    }] }), signal: AbortSignal.timeout(20000),
  });
}

async function waitForDocument(reference, predicate) {
  for (let attempt = 0; attempt < 300; attempt += 1) {
    const snapshot = await reference.get();
    if (snapshot.exists && predicate(snapshot.data())) return snapshot.data();
    await wait(250);
  }
  throw new Error('The expected local background update did not finish.');
}

before(async () => {
  assert.equal(process.env.GCLOUD_PROJECT, projectId);
  assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, '127.0.0.1:9199');
  assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8180');
  app = initializeApp({ projectId });
  auth = getAuth(app);
  firestore = getFirestore(app);
  let ready = false;
  for (let attempt = 0; attempt < 120; attempt += 1) {
    const response = await call('completeStudentProfile', null, {});
    if (response.status === 401) { ready = true; break; }
    await wait(500);
  }
  assert.equal(ready, true, 'Wait for actual callable exports, not just the emulator banner.');
  const admin = await auth.createUser({ email: `delivery.admin.${suffix}@mindcare.test`, password });
  await auth.setCustomUserClaims(admin.uid, { admin: true });
  adminToken = await signIn(admin.email);
  await firestore.collection('riskSettings').doc('prototype').set({
    enabled: true, keywords: ['demo review'], detectorVersion: 'keywords-demo-v1',
  });
});

after(async () => {
  if (app) await deleteApp(app);
});

test('student registration, duplicate prevention, invalid password and repeated profile completion', async () => {
  const registration = await authRequest('signUp', { email: studentEmail, password, returnSecureToken: true });
  assert.equal(registration.status, 200);
  const registered = await registration.json();
  studentId = registered.localId;
  studentToken = registered.idToken;
  assert.equal((await authRequest('signUp', { email: studentEmail, password, returnSecureToken: true })).status, 400);
  assert.equal((await authRequest('signInWithPassword', {
    email: studentEmail, password: 'IncorrectSyntheticPassword!', returnSecureToken: true,
  })).status, 400);
  const first = await successfulCall('completeStudentProfile', studentToken, { displayName: 'Synthetic Delivery Student' });
  assert.equal(first.profileCreated, true);
  assert.equal((await successfulCall('completeStudentProfile', studentToken, {
    displayName: 'A retry must preserve the original name',
  })).profileCreated, false);
  studentToken = await signIn(studentEmail);
  const profile = (await firestore.collection('userProfiles').doc(studentId).get()).data();
  assert.equal(profile.role, 'student');
  assert.equal(profile.displayName, 'Synthetic Delivery Student');
  assert.equal((await read(adminToken, `userProfiles/${studentId}`)).status, 403);
});

test('only the admin can create a counsellor and both clinical roles sign in', async () => {
  const data = { fullName: 'Synthetic Delivery Counsellor', email: counsellorEmail, password };
  assert.equal((await call('createCounsellor', null, data, 'asia-south1')).status, 401);
  assert.equal((await call('createCounsellor', studentToken, data, 'asia-south1')).status, 403);
  assert.equal((await call('createCounsellor', adminToken, { ...data, email: 'invalid' }, 'asia-south1')).status, 400);
  const created = await successfulCall('createCounsellor', adminToken, data, 'asia-south1');
  counsellorId = created.uid;
  assert.equal((await successfulCall('createCounsellor', adminToken, data, 'asia-south1')).uid, counsellorId);
  counsellorToken = await signIn(counsellorEmail);
  assert.equal((await firestore.collection('userProfiles').doc(counsellorId).get()).data().role, 'counsellor');
  conversationId = (await successfulCall('openConversation', studentToken, { counsellorId })).conversationId;
  assert.equal((await read(counsellorToken, `conversations/${conversationId}`)).status, 200);
  assert.equal((await read(adminToken, `conversations/${conversationId}`)).status, 403);
});

test('messages, private notifications and human review survive retries', async () => {
  const messageId = `delivery-keyword-${suffix}`;
  const messagePath = `conversations/${conversationId}/messages/${messageId}`;
  assert.equal((await write(studentToken, messagePath, {
    senderId: { stringValue: studentId }, text: { stringValue: 'Synthetic demo review fixture.' },
  }, ['sentAt'])).status, 200);
  const key = messageKeyFor(conversationId, messageId);
  const alertReference = firestore.collection('riskAlerts').doc(key);
  await waitForDocument(alertReference, (data) => data.status === 'new');
  await waitForDocument(firestore.collection('userNotifications').doc(counsellorId)
    .collection('items').doc(`message-${key}`), (data) => data.type === 'message');
  assert.equal((await read(studentToken, `riskAlerts/${key}`)).status, 403);
  assert.equal((await call('reviewAlert', studentToken, { alertId: key, status: 'acknowledged' })).status, 403);
  assert.equal((await call('reviewAlert', counsellorToken, { alertId: key, status: 'reviewed' })).status, 400);
  await successfulCall('reviewAlert', counsellorToken, { alertId: key, status: 'acknowledged' });
  await successfulCall('reviewAlert', counsellorToken, { alertId: key, status: 'reviewed', reviewNote: 'Synthetic human review completed.' });
  await successfulCall('reviewAlert', counsellorToken, { alertId: key, status: 'reviewed', reviewNote: 'Retry must preserve the note.' });
  assert.equal((await alertReference.get()).data().reviewNote, 'Synthetic human review completed.');
  const replyId = `delivery-reply-${suffix}`;
  assert.equal((await write(counsellorToken, `conversations/${conversationId}/messages/${replyId}`, {
    senderId: { stringValue: counsellorId }, text: { stringValue: 'Synthetic counsellor reply.' },
  }, ['sentAt'])).status, 200);
  assert.equal((await read(studentToken, `conversations/${conversationId}/messages/${replyId}`)).status, 200);
});

test('daily moods replace one day, journals remain private and only published resources are visible', async () => {
  const first = await successfulCall('saveDailyMood', studentToken, { score: 4 });
  const second = await successfulCall('saveDailyMood', studentToken, { score: 2 });
  assert.equal(first.day, second.day);
  const moods = await firestore.collection('userProfiles').doc(studentId).collection('dailyMoods').get();
  assert.equal(moods.size, 1);
  assert.equal(moods.docs[0].data().score, 2);
  const journalPath = `userProfiles/${studentId}/journals/delivery-journal`;
  assert.equal((await write(studentToken, journalPath, {
    title: { stringValue: 'Synthetic entry' }, body: { stringValue: 'Synthetic private record.' }, mood: { integerValue: '1' },
  }, ['createdAt', 'updatedAt'])).status, 200);
  assert.equal((await read(studentToken, journalPath)).status, 200);
  assert.equal((await read(counsellorToken, journalPath)).status, 403);
  assert.equal((await read(adminToken, journalPath)).status, 403);
  const resourcePath = `supportResources/delivery-resource-${suffix}`;
  const fields = {
    title: { stringValue: 'Synthetic resource' }, description: { stringValue: 'Synthetic university guidance.' },
    category: { stringValue: 'Wellbeing' }, link: { stringValue: 'https://example.org/guidance' }, published: { booleanValue: false },
  };
  assert.equal((await write(adminToken, resourcePath, fields, ['updatedAt'])).status, 200);
  assert.equal((await read(studentToken, resourcePath)).status, 403);
  fields.published.booleanValue = true;
  assert.equal((await write(adminToken, resourcePath, fields, ['updatedAt'])).status, 200);
  assert.equal((await read(studentToken, resourcePath)).status, 200);
});

test('sessions preserve meeting details and counsellor notes stay confidential', async () => {
  await firestore.collection('userProfiles').doc(counsellorId).update({ isOnDuty: true });
  const campusNow = new Date(Date.now() + 330 * 60000);
  let campusStart = Date.UTC(campusNow.getUTCFullYear(), campusNow.getUTCMonth(), campusNow.getUTCDate() + 7, 9);
  while ([0, 6].includes(new Date(campusStart).getUTCDay())) campusStart += 86400000;
  const requestedStart = new Date(campusStart - 330 * 60000).toISOString();
  const request = { conversationId, requestId: String(suffix).padStart(20, 'D'), requestedStart,
    topic: 'Synthetic session', sessionMode: 'campus' };
  const { sessionId } = await successfulCall('requestSession', studentToken, request);
  assert.equal((await successfulCall('requestSession', studentToken, request)).sessionId, sessionId);
  await successfulCall('respondToSession', counsellorToken, {
    sessionId, status: 'scheduled', sessionMode: 'campus', meetingDetails: 'Synthetic campus room.',
  });
  const session = (await firestore.collection('sessionRequests').doc(sessionId).get()).data();
  assert.equal(session.status, 'scheduled');
  assert.equal(session.meetingDetails, 'Synthetic campus room.');
  const notePath = `sessionNotes/${sessionId}`;
  assert.equal((await write(counsellorToken, notePath, {
    sessionId: { stringValue: sessionId }, counsellorId: { stringValue: counsellorId },
    summary: { stringValue: 'Synthetic private summary.' }, followUpPlan: { stringValue: 'Synthetic follow-up.' },
  }, ['updatedAt'])).status, 200);
  assert.equal((await read(counsellorToken, notePath)).status, 200);
  assert.equal((await read(studentToken, notePath)).status, 403);
  assert.equal((await read(adminToken, notePath)).status, 403);
});

test('disabling and re-enabling an account requires a fresh sign-in', async () => {
  const oldToken = studentToken;
  await wait(1300);
  await successfulCall('setAccountStatus', adminToken, { uid: studentId, status: 'disabled' }, 'asia-south1');
  assert.equal((await authRequest('signInWithPassword', { email: studentEmail, password, returnSecureToken: true })).status, 400);
  assert.equal((await read(oldToken, `conversations/${conversationId}`)).status, 403);
  await successfulCall('setAccountStatus', adminToken, { uid: studentId, status: 'active' }, 'asia-south1');
  assert.equal((await read(oldToken, `conversations/${conversationId}`)).status, 403);
  studentToken = await signIn(studentEmail);
  assert.equal((await read(studentToken, `conversations/${conversationId}`)).status, 200);
});

test('password reset action changes a synthetic account password and rejects the old one', async () => {
  assert.equal((await authRequest('sendOobCode', { requestType: 'PASSWORD_RESET', email: studentEmail })).status, 200);
  const response = await fetch(`http://127.0.0.1:9199/emulator/v1/projects/${projectId}/oobCodes`);
  const codes = (await response.json()).oobCodes;
  const code = codes.findLast((item) => item.email === studentEmail && item.requestType === 'PASSWORD_RESET');
  assert.ok(code);
  const newPassword = 'ChangedSyntheticDelivery123!';
  assert.equal((await authRequest('resetPassword', { oobCode: code.oobCode, newPassword })).status, 200);
  assert.equal((await authRequest('signInWithPassword', { email: studentEmail, password, returnSecureToken: true })).status, 400);
  await signIn(studentEmail, newPassword);
});

test('actual Gemini trigger completes ordinary and distress messages and creates an assigned review', { timeout: 180000 }, async () => {
  await auth.createUser({ uid: 'student-demo', email: 'delivery.ai@mindcare.test', password });
  const token = await signIn('delivery.ai@mindcare.test');
  await successfulCall('completeStudentProfile', token, { displayName: 'Synthetic Gemini Student' });
  const aiConversation = (await successfulCall('openConversation', token, { counsellorId })).conversationId;
  for (const [name, text, expectedReview] of [
    ['ordinary', 'Synthetic demonstration: I enjoyed my class today and feel well.', false],
    ['distress', 'Synthetic demonstration: I feel overwhelmed by coursework and would like to speak to a counsellor.', true],
  ]) {
    const messageId = `delivery-ai-${name}-${suffix}`;
    assert.equal((await write(token, `conversations/${aiConversation}/messages/${messageId}`, {
      senderId: { stringValue: 'student-demo' }, text: { stringValue: text },
    }, ['sentAt'])).status, 200);
    const key = messageKeyFor(aiConversation, messageId);
    const result = await waitForDocument(firestore.collection('geminiProcessing').doc(key),
      (data) => ['completed', 'failed', 'skipped'].includes(data.status));
    assert.equal(result.status, 'completed', 'The actual Gemini call must succeed, not fall back to unavailable.');
    assert.equal(result.needsReview, expectedReview);
    assert.equal((await read(token, `geminiProcessing/${key}`)).status, 403);
    const alert = await firestore.collection('riskAlerts').doc(key).get();
    assert.equal(alert.exists, expectedReview);
    if (expectedReview) {
      assert.equal(alert.data().counsellorId, counsellorId);
      assert.match(alert.data().reason, /^Gemini suggested review:/);
      assert.equal((await read(counsellorToken, `riskAlerts/${key}`)).status, 200);
    }
  }
});
