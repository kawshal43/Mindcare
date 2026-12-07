const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const {
  deviceKeyFor,
  deliveryKeyFor,
  registerDevice,
  unregisterDevice,
  deliverNotification,
} = require('../src/push_notifications');

let app;
let auth;
let firestore;
let originalSettings;
const accountNames = ['student', 'other-student', 'counsellor', 'disabled-counsellor', 'admin'];

function uidFor(name) {
  return `push-${name}-demo`;
}

function requestFor(name, data) {
  return { auth: { uid: uidFor(name), token: { auth_time: Math.floor(Date.now() / 1000) } }, data };
}

async function clearDevices(name) {
  const registrations = await firestore.collection('deviceRegistrations')
    .where('uid', '==', uidFor(name)).get();
  for (const registration of registrations.docs) {
    await registration.ref.delete();
  }
}

async function notificationFor(name, notificationId) {
  const reference = firestore.collection('userNotifications').doc(uidFor(name))
    .collection('items').doc(notificationId);
  await reference.set({
    title: 'Synthetic private title must not become a push preview',
    body: 'Synthetic private record body must not be forwarded',
    type: 'alert',
    conversationId: 'synthetic-private-conversation',
    alertId: 'synthetic-private-alert',
    createdAt: Timestamp.now(),
    isRead: false,
    pushStatus: 'pending',
  });
  return reference;
}

async function cleanup() {
  for (const name of accountNames) {
    const uid = uidFor(name);
    await clearDevices(name);
    await firestore.collection('userProfiles').doc(uid).delete();
    await firestore.recursiveDelete(firestore.collection('userNotifications').doc(uid));
    const receipts = await firestore.collection('pushDeliveries').where('uid', '==', uid).get();
    for (const receipt of receipts.docs) {
      await receipt.ref.delete();
    }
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
  originalSettings = await firestore.collection('pushSettings').doc('current').get();
  await cleanup();
  for (const name of accountNames) {
    await auth.createUser({
      uid: uidFor(name), email: `push.${name}@mindcare.test`, password: 'MindCareDemo123!',
      disabled: name === 'disabled-counsellor',
    });
    let role = 'student';
    if (name.includes('counsellor')) {
      role = 'counsellor';
    }
    await firestore.collection('userProfiles').doc(uidFor(name)).set({
      displayName: `Synthetic ${name}`,
      role,
      status: 'active',
      anonymousChat: true,
      notificationsEnabled: true,
      isOnDuty: role === 'counsellor',
      workingStartMinutes: 540,
      workingEndMinutes: 1020,
    });
  }
  await auth.setCustomUserClaims(uidFor('admin'), { admin: true });
  await firestore.collection('pushSettings').doc('current').set({ enabled: true });
});

after(async () => {
  if (app) {
    await cleanup();
    const reference = firestore.collection('pushSettings').doc('current');
    if (originalSettings.exists) {
      await reference.set(originalSettings.data());
    } else {
      await reference.delete();
    }
    await deleteApp(app);
  }
});

test('one installation moves between accounts and stale owner cleanup cannot delete its new binding', async () => {
  const installationId = 'SyntheticSharedFID000001';
  await registerDevice(requestFor('student', { installationId, platform: 'web' }));
  const reference = firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId));
  assert.equal((await reference.get()).data().uid, uidFor('student'));
  assert.equal((await reference.get()).data().audience, 'clinical');
  await registerDevice(requestFor('other-student', { installationId, platform: 'android' }));
  const rebound = (await reference.get()).data();
  assert.equal(rebound.uid, uidFor('other-student'));
  assert.equal(rebound.targetType, 'fid');
  assert.equal(rebound.audience, 'clinical');
  assert.equal(rebound.platform, 'android');
  assert.equal((await unregisterDevice(requestFor('student', { installationId }))).removed, false);
  assert.equal((await reference.get()).exists, true);
  assert.equal((await unregisterDevice(requestFor('other-student', { installationId }))).removed, true);
  assert.equal((await unregisterDevice(requestFor('other-student', { installationId }))).removed, false);
});

test('registering needs an active account and cannot choose a different UID or unsupported platform', async () => {
  const installationId = 'SyntheticValidationFID001';
  await assert.rejects(registerDevice(requestFor('student', {
    installationId, platform: 'web', uid: uidFor('other-student'),
  })), { code: 'invalid-argument' });
  await assert.rejects(registerDevice(requestFor('student', {
    installationId, platform: 'desktop',
  })), { code: 'invalid-argument' });
  for (const name of ['disabled-counsellor', 'admin']) {
    await assert.rejects(registerDevice(requestFor(name, {
      installationId, platform: 'web',
    })), { code: 'permission-denied' });
  }
  await assert.rejects(registerDevice({ data: { installationId, platform: 'web' } }), {
    code: 'unauthenticated',
  });
});

test('a disabled owner can unregister their own installation during sign-out', async () => {
  const installationId = 'SyntheticDisabledCleanup01';
  await registerDevice(requestFor('counsellor', { installationId, platform: 'ios' }));
  await auth.updateUser(uidFor('counsellor'), { disabled: true });
  await firestore.collection('userProfiles').doc(uidFor('counsellor')).update({ status: 'disabled' });
  try {
    const result = await unregisterDevice(requestFor('counsellor', { installationId }));
    assert.equal(result.removed, true);
  } finally {
    await auth.updateUser(uidFor('counsellor'), { disabled: false });
    await firestore.collection('userProfiles').doc(uidFor('counsellor')).update({ status: 'active' });
  }
});

test('default emulator delivery never attempts real FCM', async () => {
  const reference = await notificationFor('student', 'emulator-check');
  const result = await deliverNotification(uidFor('student'), reference.id);
  assert.equal(result.status, 'emulator');
  assert.equal((await reference.get()).data().pushStatus, 'emulator');
});

test('preferences prevent dispatch while leaving the in-app record readable', async () => {
  const profile = firestore.collection('userProfiles').doc(uidFor('student'));
  await profile.update({ notificationsEnabled: false });
  let calls = 0;
  const reference = await notificationFor('student', 'preference-check');
  try {
    const result = await deliverNotification(uidFor('student'), reference.id, {
      fakeMessaging: { send: async () => { calls += 1; } },
    });
    assert.equal(result.status, 'disabled');
    assert.equal(calls, 0);
    assert.equal((await reference.get()).exists, true);
    assert.equal((await reference.get()).data().isRead, false);
  } finally {
    await profile.update({ notificationsEnabled: true });
  }
});

test('fake FCM acceptance uses a generic FID payload and concurrent or later retries do not resend', async () => {
  await clearDevices('student');
  const installationId = 'SyntheticAcceptedFID00001';
  await registerDevice(requestFor('student', { installationId, platform: 'web' }));
  const reference = await notificationFor('student', 'accepted-check');
  const payloads = [];
  const fakeMessaging = {
    send: async (payload) => {
      payloads.push(payload);
      await new Promise((resolve) => setTimeout(resolve, 100));
      return 'synthetic-fcm-acceptance';
    },
  };
  await Promise.all([
    deliverNotification(uidFor('student'), reference.id, { fakeMessaging }),
    deliverNotification(uidFor('student'), reference.id, { fakeMessaging }),
  ]);
  assert.equal(payloads.length, 1);
  assert.deepEqual(payloads[0], {
    fid: installationId,
    notification: { title: 'MindCare update', body: 'Open MindCare to view an update.' },
    data: { notificationId: reference.id },
  });
  assert.equal((await reference.get()).data().pushStatus, 'accepted');
  assert.equal((await reference.get()).data().isRead, false);
  await deliverNotification(uidFor('student'), reference.id, { fakeMessaging });
  assert.equal(payloads.length, 1);
});

test('missing or expired registrations produce no_device without sending', async () => {
  await clearDevices('student');
  let calls = 0;
  const fakeMessaging = { send: async () => { calls += 1; } };
  const missing = await notificationFor('student', 'no-device-check');
  assert.equal((await deliverNotification(uidFor('student'), missing.id, { fakeMessaging })).status, 'no_device');

  const installationId = 'SyntheticExpiredFID00001';
  await registerDevice(requestFor('student', { installationId, platform: 'web' }));
  const registration = firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId));
  await registration.update({ updatedAt: Timestamp.fromMillis(Date.now() - 31 * 24 * 60 * 60 * 1000) });
  const expired = await notificationFor('student', 'expired-check');
  assert.equal((await deliverNotification(uidFor('student'), expired.id, { fakeMessaging })).status, 'no_device');
  assert.equal((await registration.get()).exists, false);
  assert.equal(calls, 0);
});

test('send failures remain visible and are not automatically retried', async () => {
  await clearDevices('student');
  await registerDevice(requestFor('student', { installationId: 'SyntheticFailureFID00001', platform: 'web' }));
  const reference = await notificationFor('student', 'failure-check');
  let calls = 0;
  const fakeMessaging = {
    send: async () => {
      calls += 1;
      throw Object.assign(new Error('Synthetic transport failure'), { code: 'messaging/internal-error' });
    },
  };
  assert.equal((await deliverNotification(uidFor('student'), reference.id, { fakeMessaging })).status, 'failed');
  await deliverNotification(uidFor('student'), reference.id, { fakeMessaging });
  assert.equal(calls, 1);
  assert.equal((await reference.get()).data().pushStatus, 'failed');
  assert.equal((await reference.get()).data().isRead, false);
});

test('invalid-FID pruning removes only the binding that actually failed', async () => {
  await clearDevices('student');
  const installationId = 'SyntheticInvalidFID000001';
  await registerDevice(requestFor('student', { installationId, platform: 'web' }));
  const reference = await notificationFor('student', 'invalid-fid-check');
  const fakeMessaging = {
    send: async () => {
      throw Object.assign(new Error('Synthetic unregistered installation'), {
        code: 'messaging/installation-id-not-registered',
      });
    },
  };
  await deliverNotification(uidFor('student'), reference.id, { fakeMessaging });
  const registration = firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId));
  assert.equal((await registration.get()).exists, false);
});

test('a stale send failure cannot prune a refreshed or reassigned binding', async () => {
  for (const newOwner of ['student', 'other-student']) {
    await clearDevices('student');
    const installationId = `SyntheticReboundFID${newOwner.replace('-', '')}001`;
    await registerDevice(requestFor('student', { installationId, platform: 'web' }));
    const reference = await notificationFor('student', `binding-race-${newOwner}`);
    const fakeMessaging = {
      send: async () => {
        await registerDevice(requestFor(newOwner, { installationId, platform: 'web' }));
        throw Object.assign(new Error('Synthetic old dispatch failure'), {
          code: 'messaging/installation-id-not-registered',
        });
      },
    };
    await deliverNotification(uidFor('student'), reference.id, { fakeMessaging });
    const saved = await firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId)).get();
    assert.equal(saved.exists, true);
    assert.equal(saved.data().uid, uidFor(newOwner));
  }
});

test('an old unfinished attempt becomes failed without another network send', async () => {
  const reference = await notificationFor('student', 'unknown-outcome-check');
  await firestore.collection('pushDeliveries').doc(deliveryKeyFor(uidFor('student'), reference.id)).set({
    uid: uidFor('student'), notificationId: reference.id, status: 'claimed',
    claimedAt: Timestamp.fromMillis(Date.now() - 10 * 60 * 1000),
  });
  let calls = 0;
  const result = await deliverNotification(uidFor('student'), reference.id, {
    fakeMessaging: { send: async () => { calls += 1; } },
  });
  assert.equal(result.status, 'failed');
  assert.equal((await reference.get()).data().pushReason, 'outcome_unknown');
  assert.equal(calls, 0);
});

test('missing live configuration and disabled Auth recipients block dispatch', async () => {
  const settingsReference = firestore.collection('pushSettings').doc('current');
  await settingsReference.delete();
  let calls = 0;
  const fakeMessaging = { send: async () => { calls += 1; } };
  const reference = await notificationFor('student', 'configuration-check');
  try {
    assert.equal((await deliverNotification(uidFor('student'), reference.id, { fakeMessaging })).status, 'disabled');
    assert.equal((await reference.get()).data().pushReason, 'push_not_configured');
  } finally {
    await settingsReference.set({ enabled: true });
  }
  const disabled = await notificationFor('disabled-counsellor', 'disabled-auth-check');
  assert.equal((await deliverNotification(uidFor('disabled-counsellor'), disabled.id, { fakeMessaging })).status, 'disabled');
  assert.equal(calls, 0);
});
