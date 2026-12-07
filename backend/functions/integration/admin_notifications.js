const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore, Timestamp } = require('firebase-admin/firestore');
const { processAdminAccountEvent, processAdminResourceEvent, adminEventIdFor } = require('../src/admin_notifications');
const { registerAdminDevice, registerDevice, unregisterDevice, deliverAdminNotification,
  deliverNotification, deviceKeyFor, deliveryKeyFor } = require('../src/push_notifications');

let app;
let auth;
let firestore;
let originalSettings;
const names = ['one', 'two', 'disabled', 'former', 'student'];
const eventIds = new Set();
const uidFor = (name) => `admin-notification-${name}-demo`;
const requestFor = (name, data, token = {}) => ({
  auth: { uid: uidFor(name), token: { admin: name !== 'student', auth_time: Math.floor(Date.now() / 1000), ...token } }, data,
});
const itemsFor = (name) => firestore.collection('adminNotifications').doc(uidFor(name)).collection('items');

async function clearDevices(name) {
  const devices = await firestore.collection('deviceRegistrations').where('uid', '==', uidFor(name)).get();
  for (const device of devices.docs) await device.ref.delete();
}

async function notificationFor(name, id) {
  const reference = itemsFor(name).doc(id);
  await reference.set({ title: 'Synthetic private title', body: 'Synthetic private body must not be forwarded',
    type: 'account', targetId: 'synthetic-private-target', createdAt: Timestamp.now(), isRead: false, pushStatus: 'pending' });
  return reference;
}

async function setPreference(name, enabled) {
  await firestore.collection('adminPreferences').doc(uidFor(name)).set({ notificationsEnabled: enabled, updatedAt: Timestamp.now() });
}

async function cleanup() {
  for (const parent of await firestore.collection('adminNotifications').listDocuments()) {
    for (const id of eventIds) await parent.collection('items').doc(id).delete();
  }
  for (const name of names) {
    const uid = uidFor(name);
    await clearDevices(name);
    await firestore.recursiveDelete(firestore.collection('adminNotifications').doc(uid));
    await firestore.recursiveDelete(firestore.collection('userNotifications').doc(uid));
    await firestore.collection('adminPreferences').doc(uid).delete();
    await firestore.collection('userProfiles').doc(uid).delete();
    const receipts = await firestore.collection('pushDeliveries').where('uid', '==', uid).get();
    for (const receipt of receipts.docs) await receipt.ref.delete();
    try { await auth.deleteUser(uid); } catch (error) {
      if (error.code !== 'auth/user-not-found') throw error;
    }
  }
  await firestore.collection('accountActivity').doc('admin-notification-fixture').delete();
  await firestore.collection('accountActivity').doc('admin-notification-malformed').delete();
}

before(async () => {
  if (process.env.GCLOUD_PROJECT !== 'demo-mindcare'
    || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099'
    || process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8080') {
    throw new Error('Admin notification helpers require local demo-mindcare Auth/Firestore emulators.');
  }
  app = initializeApp({ projectId: 'demo-mindcare' });
  auth = getAuth(app);
  firestore = getFirestore(app);
  originalSettings = await firestore.collection('pushSettings').doc('current').get();
  await cleanup();
  for (const name of names) {
    await auth.createUser({ uid: uidFor(name), email: `admin.notification.${name}@mindcare.test`,
      password: 'MindCareDemo123!', disabled: name === 'disabled' });
    if (['one', 'two', 'disabled'].includes(name)) await auth.setCustomUserClaims(uidFor(name), { admin: true });
  }
  await firestore.collection('userProfiles').doc(uidFor('student')).set({
    role: 'student', status: 'active', notificationsEnabled: true,
  });
  await firestore.collection('pushSettings').doc('current').set({ enabled: true });
});

after(async () => {
  if (app) {
    await cleanup();
    const settings = firestore.collection('pushSettings').doc('current');
    if (originalSettings?.exists) await settings.set(originalSettings.data());
    else await settings.delete();
    await deleteApp(app);
  }
});

test('account events reach only current active admins and retry without overwriting read state', async () => {
  await firestore.collection('accountActivity').doc('admin-notification-fixture').set({
    action: 'accountDisabled', accountUid: uidFor('student'), actorUid: uidFor('one'),
    email: 'synthetic-private@example.test', createdAt: Timestamp.now(),
  });
  const id = adminEventIdFor('account', uidFor('student'), 'admin-notification-fixture');
  eventIds.add(id);
  await processAdminAccountEvent('admin-notification-fixture');
  const item = await itemsFor('one').doc(id).get();
  assert.equal(item.data().type, 'account');
  assert.equal(item.data().targetId, uidFor('student'));
  assert.deepEqual(Object.keys(item.data()).sort(), ['body', 'createdAt', 'isRead', 'pushStatus', 'targetId', 'title', 'type']);
  assert.equal((await itemsFor('two').doc(id).get()).exists, true);
  for (const name of ['disabled', 'former', 'student']) assert.equal((await itemsFor(name).doc(id).get()).exists, false);
  assert.equal((await firestore.collection('adminPreferences').doc(uidFor('one')).get()).exists, false);
  await item.ref.update({ isRead: true });
  assert.equal((await processAdminAccountEvent('admin-notification-fixture')).createdCount, 0);
  assert.equal((await item.ref.get()).data().isRead, true);
});

test('resource event retries deduplicate while later edits and deletes remain distinct', async () => {
  const ids = ['create-event', 'edit-event', 'delete-event'];
  for (const eventId of ids) {
    const id = adminEventIdFor('resource', 'synthetic-deleted-resource', eventId);
    eventIds.add(id);
    await processAdminResourceEvent('synthetic-deleted-resource', eventId);
    assert.equal((await processAdminResourceEvent('synthetic-deleted-resource', eventId)).createdCount, 0);
    const item = await itemsFor('one').doc(id).get();
    assert.equal(item.data().type, 'resource');
    assert.equal(item.data().targetId, 'synthetic-deleted-resource');
  }
  await firestore.collection('accountActivity').doc('admin-notification-malformed').set({ action: 'message', accountUid: uidFor('student') });
  assert.equal((await processAdminAccountEvent('admin-notification-malformed')).status, 'ignored');
  assert.equal((await processAdminResourceEvent('../invalid', 'event')).status, 'ignored');
});

test('admin registration needs actual active claims and never accepts chosen ownership', async () => {
  const data = { installationId: 'SyntheticAdminValidationFID01', platform: 'web' };
  await assert.rejects(registerAdminDevice({ data }), { code: 'unauthenticated' });
  for (const name of ['disabled', 'former', 'student']) {
    await assert.rejects(registerAdminDevice(requestFor(name, data, { admin: true })), { code: 'permission-denied' });
  }
  await assert.rejects(registerAdminDevice(requestFor('one', { ...data, uid: uidFor('two') })), { code: 'invalid-argument' });
  await assert.rejects(registerAdminDevice(requestFor('one', data, { auth_time: 0 })), { code: 'unauthenticated' });
  await assert.rejects(registerAdminDevice(requestFor('one', data, { admin: false })), { code: 'permission-denied' });
});

test('a fresh actual emulator sign-in token passes the administrator revocation-time check', async () => {
  const response = await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-key', {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: 'admin.notification.one@mindcare.test', password: 'MindCareDemo123!', returnSecureToken: true }),
  });
  assert.equal(response.ok, true);
  const credentials = await response.json();
  const token = JSON.parse(Buffer.from(credentials.idToken.split('.')[1], 'base64url').toString('utf8'));
  assert.equal(token.user_id, uidFor('one'));
  assert.equal(token.admin, true);
  assert.equal((await registerAdminDevice({ auth: { uid: token.user_id, token },
    data: { installationId: 'SyntheticActualAdminTokenFID01', platform: 'web' } })).registered, true);
});

test('one installation moves across audiences and stale logout cannot delete a newer owner', async () => {
  const installationId = 'SyntheticAdminSharedFID00001';
  const data = { installationId, platform: 'web' };
  const reference = firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId));
  await registerAdminDevice(requestFor('one', data));
  assert.equal((await reference.get()).data().audience, 'admin');
  await registerDevice(requestFor('student', data));
  assert.equal((await reference.get()).data().audience, 'clinical');
  assert.equal((await unregisterDevice(requestFor('one', { installationId }))).removed, false);
  await registerAdminDevice(requestFor('two', data));
  assert.equal((await reference.get()).data().uid, uidFor('two'));
  assert.equal((await unregisterDevice(requestFor('student', { installationId }))).removed, false);
  await auth.updateUser(uidFor('two'), { disabled: true });
  assert.equal((await unregisterDevice(requestFor('two', { installationId }))).removed, true);
  await auth.updateUser(uidFor('two'), { disabled: false });
});

test('admin opt-in defaults off and the normal emulator path skips FCM', async () => {
  const missingPreference = await notificationFor('one', 'default-off');
  let calls = 0;
  const fakeMessaging = { send: async () => { calls += 1; } };
  assert.equal((await deliverAdminNotification(uidFor('one'), missingPreference.id, { fakeMessaging })).status, 'disabled');
  await setPreference('one', true);
  const emulated = await notificationFor('one', 'emulator-only');
  assert.equal((await deliverAdminNotification(uidFor('one'), emulated.id)).status, 'emulator');
  assert.equal(calls, 0);
  assert.equal((await missingPreference.get()).data().isRead, false);
  assert.equal((await emulated.get()).exists, true);
});

test('admin acceptance stays generic and one delivery receipt prevents repeated sends', async () => {
  await clearDevices('one');
  const installationId = 'SyntheticAdminAcceptedFID01';
  await registerAdminDevice(requestFor('one', { installationId, platform: 'web' }));
  const reference = await notificationFor('one', 'accepted');
  const payloads = [];
  const fakeMessaging = { send: async (payload) => { payloads.push(payload); await new Promise((resolve) => setTimeout(resolve, 50)); } };
  await Promise.all([deliverAdminNotification(uidFor('one'), reference.id, { fakeMessaging }),
    deliverAdminNotification(uidFor('one'), reference.id, { fakeMessaging })]);
  await deliverAdminNotification(uidFor('one'), reference.id, { fakeMessaging });
  assert.deepEqual(payloads, [{ fid: installationId,
    notification: { title: 'MindCare update', body: 'Open MindCare to view an update.' }, data: { notificationId: reference.id } }]);
  assert.equal((await reference.get()).data().pushStatus, 'accepted');
  assert.equal((await reference.get()).data().isRead, false);
  const receipt = await firestore.collection('pushDeliveries').doc(deliveryKeyFor(uidFor('one'), reference.id, 'admin')).get();
  assert.equal(receipt.data().audience, 'admin');
});

test('admin dispatch rejects clinical/legacy bindings and clinical dispatch rejects admin bindings', async () => {
  const installationId = 'SyntheticAudienceBoundary01';
  await clearDevices('one');
  await registerAdminDevice(requestFor('one', { installationId, platform: 'web' }));
  const device = firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId));
  let calls = 0;
  const fakeMessaging = { send: async () => { calls += 1; } };
  for (const audience of ['clinical', null, undefined]) {
    await device.update({ audience: audience === undefined ? FieldValue.delete() : audience });
    const reference = await notificationFor('one', `wrong-audience-${String(audience)}`);
    assert.equal((await deliverAdminNotification(uidFor('one'), reference.id, { fakeMessaging })).status, 'no_device');
  }
  await clearDevices('student');
  await registerDevice(requestFor('student', { installationId, platform: 'web' }));
  await device.update({ audience: 'admin' });
  const reference = firestore.collection('userNotifications').doc(uidFor('student')).collection('items').doc('clinical-boundary');
  await reference.set({ isRead: false, pushStatus: 'pending' });
  assert.equal((await deliverNotification(uidFor('student'), reference.id, { fakeMessaging })).status, 'no_device');
  assert.equal(calls, 0);
  await device.update({ audience: FieldValue.delete() });
  const legacy = reference.parent.doc('clinical-legacy');
  await legacy.set({ isRead: false, pushStatus: 'pending' });
  assert.equal((await deliverNotification(uidFor('student'), legacy.id, { fakeMessaging })).status, 'accepted');
  assert.equal(calls, 1);
});

test('admin preference, live configuration and actual role changes prevent dispatch', async () => {
  let calls = 0;
  const fakeMessaging = { send: async () => { calls += 1; } };
  await setPreference('one', false);
  const preference = await notificationFor('one', 'preference-off');
  assert.equal((await deliverAdminNotification(uidFor('one'), preference.id, { fakeMessaging })).status, 'disabled');
  await setPreference('one', true);
  await firestore.collection('pushSettings').doc('current').delete();
  const missingConfig = await notificationFor('one', 'no-config');
  assert.equal((await deliverAdminNotification(uidFor('one'), missingConfig.id, { fakeMessaging })).status, 'disabled');
  await firestore.collection('pushSettings').doc('current').set({ enabled: true });
  for (const name of ['disabled', 'former']) {
    await setPreference(name, true);
    const reference = await notificationFor(name, `inactive-${name}`);
    assert.equal((await deliverAdminNotification(uidFor(name), reference.id, { fakeMessaging })).status, 'disabled');
  }
  assert.equal(calls, 0);
});

test('each admin device checks current role again before sending', async () => {
  await clearDevices('one');
  for (const suffix of ['01', '02']) await registerAdminDevice(requestFor('one', { installationId: `SyntheticAdminRecheckFID${suffix}`, platform: 'web' }));
  const reference = await notificationFor('one', 'role-recheck');
  let calls = 0;
  const fakeMessaging = { send: async () => { calls += 1; await auth.setCustomUserClaims(uidFor('one'), {}); } };
  try {
    assert.equal((await deliverAdminNotification(uidFor('one'), reference.id, { fakeMessaging })).status, 'accepted');
    assert.equal(calls, 1);
  } finally {
    await auth.setCustomUserClaims(uidFor('one'), { admin: true });
  }
});

test('failed admin sends stay visible, do not replay and cannot prune a rebound device', async () => {
  await clearDevices('one');
  const installationId = 'SyntheticAdminReboundFailure01';
  await registerAdminDevice(requestFor('one', { installationId, platform: 'web' }));
  const reference = await notificationFor('one', 'failure-rebound');
  let calls = 0;
  const fakeMessaging = { send: async () => {
    calls += 1;
    await registerDevice(requestFor('student', { installationId, platform: 'web' }));
    throw Object.assign(new Error('Synthetic transport failure'), { code: 'messaging/installation-id-not-registered' });
  } };
  assert.equal((await deliverAdminNotification(uidFor('one'), reference.id, { fakeMessaging })).status, 'failed');
  await deliverAdminNotification(uidFor('one'), reference.id, { fakeMessaging });
  assert.equal(calls, 1);
  const rebound = await firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId)).get();
  assert.equal(rebound.data().uid, uidFor('student'));
  assert.equal(rebound.data().audience, 'clinical');
  assert.equal((await reference.get()).data().isRead, false);
});
