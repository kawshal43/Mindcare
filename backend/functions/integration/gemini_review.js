const assert = require('node:assert/strict');
const { after, before, beforeEach, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { processGeminiMessage, processGeminiMessageWithRetries, readGeminiSettings } = require('../src/gemini_message_review');
const { processMessage } = require('../src/messaging');
const { messageKeyFor, reviewAlert } = require('../src/risk_alerts');

const projectId = 'demo-mindcare-ai';
const prefix = `ai-integration-${Date.now()}`;
const accountNames = ['student', 'other-student', 'counsellor', 'other-counsellor'];
const fixtureIds = [];
const originalUsage = new Map();
const syntheticKey = 'synthetic-integration-key';
const syntheticText = 'Private synthetic review fixture content.';
let app;
let auth;
let firestore;
let originalPrototypeSettings;

function uidFor(name) {
  return `${prefix}-account-${name}`;
}

function environment(overrides = {}) {
  return {
    GCLOUD_PROJECT: projectId,
    FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9199',
    FIRESTORE_EMULATOR_HOST: '127.0.0.1:8180',
    FUNCTIONS_EMULATOR: 'true',
    GEMINI_ENABLED: 'true',
    GEMINI_MODEL: 'gemini-test-model',
    GEMINI_SYNTHETIC_STUDENT_IDS: uidFor('student'),
    ...overrides,
  };
}

function ordinaryDecision() {
  return { needsReview: false, reasonCode: 'none' };
}

function flaggedDecision() {
  return { needsReview: true, reasonCode: 'distress' };
}

function transientFailure() {
  const error = new Error(`Do not persist ${syntheticText} or ${syntheticKey}`);
  error.code = 'timeout';
  error.retryable = true;
  throw error;
}

async function fixtureFor(name, { student = 'student', sender = student, text = syntheticText } = {}) {
  const conversationId = `${prefix}-${name}`;
  const messageId = 'synthetic-message';
  const conversation = firestore.collection('conversations').doc(conversationId);
  fixtureIds.push(conversationId);
  await conversation.set({
    studentId: uidFor(student), counsellorId: uidFor('counsellor'),
    studentAlias: 'Synthetic Student Alias', counsellorName: 'Synthetic Counsellor',
    lastMessage: '', lastSenderId: '', lastMessageId: '',
    lastMessageAt: Timestamp.fromMillis(1000), studentReadAt: null, counsellorReadAt: null,
  });
  await conversation.collection('messages').doc(messageId).set({
    senderId: uidFor(sender), text, sentAt: Timestamp.now(),
  });
  const key = messageKeyFor(conversationId, messageId);
  return {
    conversationId, messageId, conversation, key,
    receipt: firestore.collection('geminiProcessing').doc(key),
    alert: firestore.collection('riskAlerts').doc(key),
  };
}

function review(fixture, analyze = ordinaryDecision, overrides = {}) {
  return processGeminiMessage(fixture.conversationId, fixture.messageId, {
    environment: environment(), apiKey: syntheticKey, firestore, auth, analyze, ...overrides,
  });
}

async function notificationsFor(fixture) {
  return firestore.collection('userNotifications').doc(uidFor('counsellor')).collection('items')
    .where('conversationId', '==', fixture.conversationId).get();
}

function reviewRequest(fixture, status, reviewNote) {
  return {
    auth: { uid: uidFor('counsellor'), token: { auth_time: Math.floor(Date.now() / 1000) } },
    data: { alertId: fixture.key, status, reviewNote },
  };
}

async function usageReference() {
  const day = new Date().toISOString().slice(0, 10);
  const reference = firestore.collection('geminiUsage').doc(day);
  if (!originalUsage.has(day)) {
    originalUsage.set(day, await reference.get());
  }
  return reference;
}

async function cleanup() {
  for (const conversationId of fixtureIds) {
    await firestore.recursiveDelete(firestore.collection('conversations').doc(conversationId));
    for (const collectionName of ['geminiProcessing', 'messageProcessing', 'riskAlerts']) {
      const records = await firestore.collection(collectionName)
        .where('conversationId', '==', conversationId).get();
      for (const record of records.docs) await record.ref.delete();
    }
  }
  for (const name of accountNames) {
    const uid = uidFor(name);
    await firestore.collection('userProfiles').doc(uid).delete();
    await firestore.recursiveDelete(firestore.collection('userNotifications').doc(uid));
    try {
      await auth.deleteUser(uid);
    } catch (error) {
      if (error.code !== 'auth/user-not-found') throw error;
    }
  }
  for (const [day, snapshot] of originalUsage) {
    const reference = firestore.collection('geminiUsage').doc(day);
    if (snapshot.exists) await reference.set(snapshot.data());
    else await reference.delete();
  }
}

before(async () => {
  if (process.env.GCLOUD_PROJECT !== projectId
    || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9199'
    || process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8180') {
    throw new Error('Gemini integration tests require the isolated demo-mindcare-ai emulators.');
  }
  app = initializeApp({ projectId });
  auth = getAuth(app);
  firestore = getFirestore(app);
  originalPrototypeSettings = await firestore.collection('riskSettings').doc('prototype').get();
  await firestore.collection('riskSettings').doc('prototype').set({
    enabled: true, keywords: ['demo review'], detectorVersion: 'keywords-demo-v1',
  });
  for (const name of accountNames) {
    await auth.createUser({
      uid: uidFor(name), email: `${name}.${prefix}@mindcare.test`, password: 'SyntheticDemo123!',
    });
    const role = name.includes('counsellor') ? 'counsellor' : 'student';
    await firestore.collection('userProfiles').doc(uidFor(name)).set({
      displayName: `Synthetic ${name}`, role, status: 'active', anonymousChat: true,
    });
  }
});

beforeEach(async () => {
  if (app) await (await usageReference()).delete();
});

after(async () => {
  if (!app) return;
  try {
    await cleanup();
    const reference = firestore.collection('riskSettings').doc('prototype');
    if (originalPrototypeSettings?.exists) await reference.set(originalPrototypeSettings.data());
    else await reference.delete();
  } finally {
    await deleteApp(app);
  }
});

test('ordinary analysis completes separately from normal message processing', async () => {
  const fixture = await fixtureFor('ordinary');
  await processMessage(fixture.conversationId, fixture.messageId);
  assert.deepEqual(await review(fixture), { status: 'completed', needsReview: false });
  const receipt = (await fixture.receipt.get()).data();
  assert.equal(receipt.status, 'completed');
  assert.equal(receipt.reasonCode, 'none');
  assert.equal(receipt.attempts, 1);
  assert.equal((await fixture.alert.get()).exists, false);
  assert.equal((await firestore.collection('messageProcessing').doc(fixture.key).get()).exists, true);
  const notifications = await notificationsFor(fixture);
  assert.equal(notifications.size, 1);
  assert.equal(notifications.docs[0].data().type, 'message');
});

test('Gemini-first and keyword-first triggers preserve a counsellor review and notification', async () => {
  for (const order of ['gemini-first', 'keyword-first']) {
    const fixture = await fixtureFor(order, { text: 'Synthetic demo review marker.' });
    if (order === 'gemini-first') await review(fixture, flaggedDecision);
    else await processMessage(fixture.conversationId, fixture.messageId);
    await reviewAlert(reviewRequest(fixture, 'acknowledged', 'Synthetic acknowledgement.'));
    await reviewAlert(reviewRequest(fixture, 'reviewed', 'Synthetic follow-up recorded.'));
    const reviewed = (await fixture.alert.get()).data();
    if (order === 'gemini-first') await processMessage(fixture.conversationId, fixture.messageId);
    else await review(fixture, flaggedDecision);
    await review(fixture, flaggedDecision);
    const repeated = (await fixture.alert.get()).data();
    assert.equal(repeated.status, 'reviewed');
    assert.equal(repeated.reviewNote, 'Synthetic follow-up recorded.');
    assert.equal(repeated.reviewedAt.toMillis(), reviewed.reviewedAt.toMillis());
    assert.equal(repeated.reason, reviewed.reason);
    const alerts = await firestore.collection('riskAlerts').where('conversationId', '==', fixture.conversationId).get();
    assert.equal(alerts.size, 1);
    const notifications = await notificationsFor(fixture);
    assert.deepEqual(notifications.docs.map((record) => record.data().type).sort(), ['alert', 'message']);
  }
});

test('concurrent duplicate events reserve only one Gemini call', async () => {
  const fixture = await fixtureFor('concurrent');
  let callCount = 0;
  let signalEntered;
  let releaseAnalysis;
  const entered = new Promise((resolve) => { signalEntered = resolve; });
  const held = new Promise((resolve) => { releaseAnalysis = resolve; });
  const analyze = async () => {
    callCount += 1;
    signalEntered();
    await held;
    return flaggedDecision();
  };
  const first = review(fixture, analyze);
  await entered;
  const second = review(fixture, analyze);
  const settled = Promise.allSettled([first, second]);
  try {
    await assert.rejects(second, /pending/);
  } finally {
    releaseAnalysis();
  }
  const results = await settled;
  assert.equal(results[0].status, 'fulfilled');
  assert.equal(results[1].status, 'rejected');
  assert.equal(callCount, 1);
  assert.equal((await fixture.receipt.get()).data().attempts, 1);
  assert.equal((await fixture.alert.get()).exists, true);
  assert.equal((await notificationsFor(fixture)).size, 1);
});

test('a failed analysis can retry after a normal message notification has completed', async () => {
  const fixture = await fixtureFor('retry');
  await processMessage(fixture.conversationId, fixture.messageId);
  await assert.rejects(review(fixture, transientFailure), /pending/);
  assert.equal((await fixture.receipt.get()).data().status, 'pending');
  assert.equal((await notificationsFor(fixture)).size, 1);
  await assert.rejects(review(fixture), /pending/);
  await fixture.receipt.update({ retryAt: Timestamp.fromMillis(0) });
  assert.deepEqual(await review(fixture, flaggedDecision), { status: 'completed', needsReview: true });
  assert.equal((await fixture.receipt.get()).data().attempts, 2);
  assert.equal((await notificationsFor(fixture)).size, 2);
});

test('three transient failures stop retries and request human review', async () => {
  const fixture = await fixtureFor('attempt-limit');
  let calls = 0;
  const fail = () => { calls += 1; return transientFailure(); };
  for (let attempt = 1; attempt <= 3; attempt += 1) {
    if (attempt < 3) {
      await assert.rejects(review(fixture, fail), /pending/);
      await fixture.receipt.update({ retryAt: Timestamp.fromMillis(0) });
    } else {
      assert.deepEqual(await review(fixture, fail), { status: 'failed', needsReview: true });
    }
    assert.equal((await fixture.receipt.get()).data().attempts, attempt);
  }
  assert.deepEqual(await review(fixture, fail), { status: 'failed' });
  assert.equal(calls, 3);
  assert.equal((await fixture.alert.get()).data().reason, 'Automated review unavailable. Human review required.');
});

test('the trigger wrapper automatically retries a transient failure in the emulator', async () => {
  const fixture = await fixtureFor('automatic-retry');
  let calls = 0;
  const outcome = await processGeminiMessageWithRetries(fixture.conversationId, fixture.messageId, {
    environment: environment(), apiKey: syntheticKey, firestore, auth,
    analyze: () => {
      calls += 1;
      if (calls === 1) return transientFailure();
      return flaggedDecision();
    },
  });
  assert.deepEqual(outcome, { status: 'completed', needsReview: true });
  assert.equal(calls, 2);
  assert.equal((await fixture.receipt.get()).data().attempts, 2);
  assert.equal((await fixture.alert.get()).exists, true);
});

test('expired reservations recover and exhausted expired leases request human review', async () => {
  for (const attempts of [1, 3]) {
    const fixture = await fixtureFor(`expired-${attempts}`);
    await fixture.receipt.set({
      conversationId: fixture.conversationId, messageId: fixture.messageId,
      status: 'pending', attempts, leaseId: 'expired', leaseUntil: Timestamp.fromMillis(0), retryAt: null,
    });
    let calls = 0;
    const result = await review(fixture, () => { calls += 1; return ordinaryDecision(); });
    if (attempts === 1) {
      assert.deepEqual(result, { status: 'completed', needsReview: false });
      assert.equal(calls, 1);
      assert.equal((await fixture.receipt.get()).data().attempts, 2);
    } else {
      assert.deepEqual(result, { status: 'failed', needsReview: true });
      assert.equal(calls, 0);
      assert.equal((await fixture.receipt.get()).data().errorCode, 'attempts_exhausted');
      assert.equal((await fixture.alert.get()).exists, true);
    }
  }
});

test('a stale worker cannot overwrite a newer completed result or human review', async () => {
  const fixture = await fixtureFor('stale-worker');
  let signalEntered;
  let releaseAnalysis;
  const entered = new Promise((resolve) => { signalEntered = resolve; });
  const held = new Promise((resolve) => { releaseAnalysis = resolve; });
  const oldWorker = review(fixture, async () => {
    signalEntered();
    await held;
    return ordinaryDecision();
  });
  await entered;
  let completedReceipt;
  let reviewedAlert;
  try {
    const oldLeaseId = (await fixture.receipt.get()).data().leaseId;
    await fixture.receipt.update({ leaseUntil: Timestamp.fromMillis(0) });
    assert.deepEqual(await review(fixture, flaggedDecision), { status: 'completed', needsReview: true });
    await reviewAlert(reviewRequest(fixture, 'acknowledged', 'Newer review acknowledged.'));
    await reviewAlert(reviewRequest(fixture, 'reviewed', 'Newer follow-up recorded.'));
    completedReceipt = (await fixture.receipt.get()).data();
    reviewedAlert = (await fixture.alert.get()).data();
    assert.notEqual(completedReceipt.leaseId, oldLeaseId);
    assert.equal(completedReceipt.attempts, 2);
  } finally {
    releaseAnalysis();
  }
  assert.deepEqual(await oldWorker, { status: 'superseded' });
  assert.deepEqual((await fixture.receipt.get()).data(), completedReceipt);
  assert.deepEqual((await fixture.alert.get()).data(), reviewedAlert);
  assert.equal((await notificationsFor(fixture)).size, 1);
});

test('a transient Auth error retries without storing provider details or sending text early', async () => {
  const fixture = await fixtureFor('auth-retry');
  let authRequests = 0;
  let analysisCalls = 0;
  const temporaryAuth = {
    getUsers: async (identifiers) => {
      authRequests += 1;
      if (authRequests === 1) {
        throw new Error(`Private Auth details: ${syntheticKey} ${uidFor('student')}`);
      }
      return auth.getUsers(identifiers);
    },
  };
  const analyze = () => {
    analysisCalls += 1;
    return flaggedDecision();
  };
  await assert.rejects(review(fixture, analyze, { auth: temporaryAuth }), /pending/);
  assert.equal(analysisCalls, 0);
  const failedReceipt = (await fixture.receipt.get()).data();
  assert.equal(failedReceipt.status, 'pending');
  assert.equal(failedReceipt.errorCode, 'analysis_unavailable');
  const serialized = JSON.stringify(failedReceipt);
  for (const privateValue of ['Private Auth details', syntheticKey, uidFor('student')]) {
    assert.equal(serialized.includes(privateValue), false);
  }
  await fixture.receipt.update({ retryAt: Timestamp.fromMillis(0) });
  assert.deepEqual(await review(fixture, analyze, { auth: temporaryAuth }), {
    status: 'completed', needsReview: true,
  });
  assert.equal(authRequests, 2);
  assert.equal(analysisCalls, 1);
  assert.equal((await fixture.receipt.get()).data().attempts, 2);
  assert.equal((await fixture.alert.get()).exists, true);
});

test('the default UTC daily quota remains atomic under concurrent requests', async () => {
  assert.equal(readGeminiSettings(environment()).maxRequestsPerDay, 50);
  const usage = await usageReference();
  await usage.set({ requestCount: 49, updatedAt: Timestamp.now() });
  const first = await fixtureFor('quota-first');
  const second = await fixtureFor('quota-second');
  let calls = 0;
  const analyze = () => { calls += 1; return ordinaryDecision(); };
  const outcomes = await Promise.all([review(first, analyze), review(second, analyze)]);
  assert.deepEqual(outcomes.map((outcome) => outcome.status).sort(), ['completed', 'failed']);
  assert.equal(calls, 1);
  assert.equal((await usage.get()).data().requestCount, 50);
  const receipts = await Promise.all([first.receipt.get(), second.receipt.get()]);
  assert.equal(receipts.filter((receipt) => receipt.data().errorCode === 'daily_limit').length, 1);
});

test('missing keys, rejected keys and blocked output create explicit unavailable-review flags', async () => {
  for (const name of ['missing-key', 'rejected-key', 'blocked-output']) {
    const fixture = await fixtureFor(name);
    let outcome;
    if (name === 'missing-key') {
      outcome = await processGeminiMessage(fixture.conversationId, fixture.messageId, {
        environment: environment(), apiKey: '', firestore, auth,
      });
    } else {
      outcome = await review(fixture, () => {
        const error = new Error('Provider details must not be persisted.');
        error.code = name === 'rejected-key' ? 'request_rejected' : 'blocked';
        error.retryable = false;
        throw error;
      });
    }
    assert.deepEqual(outcome, { status: 'failed', needsReview: true });
    assert.equal((await fixture.alert.get()).data().reason, 'Automated review unavailable. Human review required.');
    const receipt = (await fixture.receipt.get()).data();
    assert.equal(receipt.status, 'failed');
    assert.equal(receipt.reasonCode, null);
  }
});

test('counsellor replies and unallowlisted students never enter external analysis', async () => {
  let calls = 0;
  const analyze = () => { calls += 1; return flaggedDecision(); };
  const fixtures = [
    await fixtureFor('counsellor-reply', { sender: 'counsellor' }),
    await fixtureFor('unallowlisted', { student: 'other-student' }),
  ];
  for (const fixture of fixtures) {
    assert.deepEqual(await review(fixture, analyze), { status: 'not_applicable' });
    assert.equal((await fixture.receipt.get()).exists, false);
    assert.equal((await fixture.alert.get()).exists, false);
  }
  assert.equal(calls, 0);
});

test('inactive profiles and disabled or admin Auth accounts never reach Gemini', async () => {
  let calls = 0;
  const analyze = () => { calls += 1; return flaggedDecision(); };
  for (const name of ['student', 'counsellor']) {
    const fixture = await fixtureFor(`inactive-profile-${name}`);
    const profile = firestore.collection('userProfiles').doc(uidFor(name));
    await profile.update({ status: 'disabled' });
    try {
      assert.deepEqual(await review(fixture, analyze), { status: 'participant_inactive' });
      assert.equal((await fixture.receipt.get()).exists, false);
    } finally {
      await profile.update({ status: 'active' });
    }
  }
  for (const name of ['student', 'counsellor']) {
    const fixture = await fixtureFor(`disabled-auth-${name}`);
    await auth.updateUser(uidFor(name), { disabled: true });
    try {
      assert.deepEqual(await review(fixture, analyze), { status: 'skipped' });
      assert.equal((await fixture.alert.get()).exists, false);
    } finally {
      await auth.updateUser(uidFor(name), { disabled: false });
    }
  }
  const adminFixture = await fixtureFor('admin-auth');
  await auth.setCustomUserClaims(uidFor('student'), { admin: true });
  try {
    assert.deepEqual(await review(adminFixture, analyze), { status: 'skipped' });
  } finally {
    await auth.setCustomUserClaims(uidFor('student'), {});
  }
  assert.equal(calls, 0);
});

test('participant changes while Gemini is running prevent a stale alert', async () => {
  const fixture = await fixtureFor('participant-change');
  const profile = firestore.collection('userProfiles').doc(uidFor('student'));
  try {
    const result = await review(fixture, async () => {
      await profile.update({ status: 'disabled' });
      return flaggedDecision();
    });
    assert.deepEqual(result, { status: 'skipped' });
    assert.equal((await fixture.alert.get()).exists, false);
    assert.equal((await fixture.receipt.get()).data().status, 'skipped');
  } finally {
    await profile.update({ status: 'active' });
  }
});

test('processing and quota records contain routing metadata without message text, keys or identity fields', async () => {
  const fixture = await fixtureFor('private-metadata');
  await assert.rejects(review(fixture, transientFailure), /pending/);
  const receipt = (await fixture.receipt.get()).data();
  for (const forbiddenField of ['text', 'apiKey', 'studentId', 'counsellorId', 'studentAlias', 'displayName']) {
    assert.equal(Object.hasOwn(receipt, forbiddenField), false);
  }
  const usage = (await (await usageReference()).get()).data();
  assert.deepEqual(Object.keys(usage).sort(), ['requestCount', 'updatedAt']);
  const serialized = JSON.stringify({ receipt, usage });
  for (const privateValue of [syntheticText, syntheticKey, uidFor('student'), uidFor('counsellor'), 'Synthetic Student Alias']) {
    assert.equal(serialized.includes(privateValue), false);
  }
  assert.equal(receipt.errorCode, 'timeout');
});
