const { createHash } = require('node:crypto');
const { getApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore, Timestamp } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { HttpsError } = require('firebase-functions/v2/https');
const { requireActiveUser } = require('./access');
const { activeAdminAccount, requireActiveAdmin } = require('./admin_access');
const { requireCurrentSession } = require('./auth_session');

const registrationMaximumAgeMs = 30 * 24 * 60 * 60 * 1000;
const unfinishedAttemptMaximumAgeMs = 5 * 60 * 1000;

function installationIdFrom(data, allowPlatform) {
  if (!data || typeof data !== 'object' || Array.isArray(data)) {
    throw new HttpsError('invalid-argument', 'Provide a Firebase installation ID.');
  }
  for (const field of Object.keys(data)) {
    if (field !== 'installationId' && !(allowPlatform && field === 'platform')) {
      throw new HttpsError('invalid-argument', 'Only installation ID and platform may be supplied.');
    }
  }
  const installationId = data.installationId;
  if (typeof installationId !== 'string' || !/^[A-Za-z0-9_-]{16,200}$/.test(installationId)) {
    throw new HttpsError('invalid-argument', 'Provide a valid Firebase installation ID.');
  }
  return installationId;
}

function deviceKeyFor(installationId) {
  return createHash('sha256').update(installationId).digest('hex');
}

function deliveryKeyFor(uid, notificationId, audience = 'clinical') {
  if (audience === 'admin') {
    return createHash('sha256').update(JSON.stringify(['admin', uid, notificationId])).digest('hex');
  }
  return createHash('sha256').update(JSON.stringify([uid, notificationId])).digest('hex');
}

function genericPushMessage(installationId, notificationId) {
  return {
    fid: installationId,
    notification: { title: 'MindCare update', body: 'Open MindCare to view an update.' },
    data: { notificationId },
  };
}

async function registerDevice(request) {
  const user = await requireActiveUser(request);
  const installationId = installationIdFrom(request.data, true);
  const platform = request.data.platform;
  if (!['android', 'ios', 'web'].includes(platform)) {
    throw new HttpsError('invalid-argument', 'Choose android, ios or web.');
  }
  const firestore = getFirestore();
  await firestore.runTransaction(async (transaction) => {
    const profileSnapshot = await transaction.get(firestore.collection('userProfiles').doc(user.uid));
    const profile = profileSnapshot.data();
    if (profile?.status !== 'active' || !['student', 'counsellor'].includes(profile.role)) {
      throw new HttpsError('permission-denied', 'This account cannot register a device.');
    }
    transaction.set(firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId)), {
      uid: user.uid,
      installationId,
      platform,
      updatedAt: FieldValue.serverTimestamp(),
      targetType: 'fid',
      audience: 'clinical',
    });
  });
  return { registered: true };
}

async function registerAdminDevice(request) {
  const user = await requireActiveAdmin(request);
  const installationId = installationIdFrom(request.data, true);
  const platform = request.data.platform;
  if (!['android', 'ios', 'web'].includes(platform)) {
    throw new HttpsError('invalid-argument', 'Choose android, ios or web.');
  }
  await getFirestore().collection('deviceRegistrations').doc(deviceKeyFor(installationId)).set({
    uid: user.uid, installationId, platform, updatedAt: FieldValue.serverTimestamp(),
    targetType: 'fid', audience: 'admin',
  });
  return { registered: true };
}

async function unregisterDevice(request) {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError('unauthenticated', 'Sign in before removing a device registration.');
  }
  const installationId = installationIdFrom(request.data, false);
  let account;
  try {
    account = await getAuth().getUser(uid);
  } catch (error) {
    if (error.code === 'auth/user-not-found') {
      throw new HttpsError('unauthenticated', 'Sign in again to continue.');
    }
    throw new HttpsError('unavailable', 'Could not verify this session. Please retry.');
  }
  requireCurrentSession(request, account);
  const reference = getFirestore().collection('deviceRegistrations').doc(deviceKeyFor(installationId));
  return getFirestore().runTransaction(async (transaction) => {
    const snapshot = await transaction.get(reference);
    if (!snapshot.exists || snapshot.data().uid !== uid) {
      return { removed: false };
    }
    // Disabled owners can clean up while their authenticated session is unrevoked.
    transaction.delete(reference);
    return { removed: true };
  });
}

function isEmulatorEnvironment() {
  const projectId = getApp().options.projectId || process.env.GCLOUD_PROJECT || '';
  return projectId.startsWith('demo-') || process.env.FUNCTIONS_EMULATOR === 'true'
    || Boolean(process.env.FIREBASE_AUTH_EMULATOR_HOST) || Boolean(process.env.FIRESTORE_EMULATOR_HOST);
}

async function claimDelivery(uid, notificationId, audience) {
  const firestore = getFirestore();
  const collectionName = audience === 'admin' ? 'adminNotifications' : 'userNotifications';
  const notificationReference = firestore.collection(collectionName).doc(uid)
    .collection('items').doc(notificationId);
  const receiptReference = firestore.collection('pushDeliveries').doc(deliveryKeyFor(uid, notificationId, audience));
  return firestore.runTransaction(async (transaction) => {
    const notification = await transaction.get(notificationReference);
    const receipt = await transaction.get(receiptReference);
    if (!notification.exists) {
      return { claimed: false, status: 'missing' };
    }
    if (receipt.exists) {
      const previous = receipt.data();
      if (previous.status === 'claimed') {
        const claimedAt = previous.claimedAt;
        if (claimedAt instanceof Timestamp
          && Date.now() - claimedAt.toMillis() > unfinishedAttemptMaximumAgeMs) {
          transaction.update(receiptReference, {
            status: 'failed', reason: 'outcome_unknown', completedAt: FieldValue.serverTimestamp(),
          });
          transaction.update(notificationReference, { pushStatus: 'failed', pushReason: 'outcome_unknown' });
          return { claimed: false, status: 'failed' };
        }
        return { claimed: false, status: 'pending' };
      }
      return { claimed: false, status: previous.status };
    }
    transaction.create(receiptReference, {
      uid,
      notificationId,
      audience,
      status: 'claimed',
      claimedAt: FieldValue.serverTimestamp(),
    });
    return { claimed: true, notificationReference, receiptReference };
  });
}

async function finishDelivery(claim, status, reason, acceptedCount = 0, failedCount = 0) {
  await getFirestore().runTransaction(async (transaction) => {
    const notification = await transaction.get(claim.notificationReference);
    const receipt = await transaction.get(claim.receiptReference);
    if (receipt.data()?.status !== 'claimed') {
      return;
    }
    transaction.update(claim.receiptReference, {
      status,
      reason,
      acceptedCount,
      failedCount,
      completedAt: FieldValue.serverTimestamp(),
    });
    if (notification.exists) {
      transaction.update(claim.notificationReference, { pushStatus: status, pushReason: reason });
    }
  });
  return { status };
}

async function currentRegistration(reference, uid, audience) {
  return getFirestore().runTransaction(async (transaction) => {
    const registrationSnapshot = await transaction.get(reference);
    const preferenceCollection = audience === 'admin' ? 'adminPreferences' : 'userProfiles';
    const preferenceSnapshot = await transaction.get(getFirestore().collection(preferenceCollection).doc(uid));
    const preference = preferenceSnapshot.data();
    if (preference?.notificationsEnabled !== true || (audience === 'clinical'
      && (preference.status !== 'active' || !['student', 'counsellor'].includes(preference.role)))) {
      return { disabled: true };
    }
    const registration = registrationSnapshot.data();
    if (!registration || registration.uid !== uid || registration.targetType !== 'fid'
      || (registration.audience === undefined ? 'clinical' : registration.audience) !== audience
      || !(registration.updatedAt instanceof Timestamp)) {
      return null;
    }
    if (Date.now() - registration.updatedAt.toMillis() > registrationMaximumAgeMs) {
      transaction.delete(reference);
      return null;
    }
    return registration;
  });
}

async function removeInvalidRegistration(reference, expected) {
  await getFirestore().runTransaction(async (transaction) => {
    const snapshot = await transaction.get(reference);
    const current = snapshot.data();
    if (current?.uid === expected.uid && current.installationId === expected.installationId
      && current.audience === expected.audience
      && current.updatedAt instanceof Timestamp && current.updatedAt.isEqual(expected.updatedAt)) {
      transaction.delete(reference);
    }
  });
}

async function recipientIsActive(uid, audience) {
  if (audience === 'admin') return Boolean(await activeAdminAccount(uid));
  const account = await getAuth().getUser(uid);
  return !account.disabled && account.customClaims?.admin !== true;
}

async function deliverOwnedNotification(uid, notificationId, audience, { fakeMessaging } = {}) {
  const claim = await claimDelivery(uid, notificationId, audience);
  if (!claim.claimed) {
    return { status: claim.status };
  }
  try {
    const firestore = getFirestore();
    const preferenceCollection = audience === 'admin' ? 'adminPreferences' : 'userProfiles';
    const preference = (await firestore.collection(preferenceCollection).doc(uid).get()).data();
    if (!(await recipientIsActive(uid, audience)) || preference?.notificationsEnabled !== true
      || (audience === 'clinical' && (preference.status !== 'active'
        || !['student', 'counsellor'].includes(preference.role)))) {
      return finishDelivery(claim, 'disabled', 'recipient_or_preferences_inactive');
    }
    // Only tests inject a fake sender. Emulator wrappers never initialize real FCM.
    if (isEmulatorEnvironment() && !fakeMessaging) {
      return finishDelivery(claim, 'emulator', 'local_demo');
    }
    const settings = (await firestore.collection('pushSettings').doc('current').get()).data();
    if (settings?.enabled !== true) {
      return finishDelivery(claim, 'disabled', 'push_not_configured');
    }

    const registrations = await firestore.collection('deviceRegistrations')
      .where('uid', '==', uid).orderBy('updatedAt', 'desc').limit(10).get();
    let acceptedCount = 0;
    let failedCount = 0;
    let becameDisabled = false;
    for (const snapshot of registrations.docs) {
      const registration = await currentRegistration(snapshot.ref, uid, audience);
      if (registration?.disabled) {
        becameDisabled = true;
        break;
      }
      if (!registration) {
        continue;
      }
      if (!(await recipientIsActive(uid, audience))) {
        becameDisabled = true;
        break;
      }
      try {
        let messaging = fakeMessaging;
        if (!messaging) {
          messaging = getMessaging();
        }
        await messaging.send(genericPushMessage(registration.installationId, notificationId));
        acceptedCount += 1;
      } catch (error) {
        failedCount += 1;
        if (['messaging/installation-id-not-registered', 'messaging/registration-token-not-registered',
          'messaging/invalid-registration-token'].includes(error.code)) {
          await removeInvalidRegistration(snapshot.ref, registration);
        }
      }
    }
    if (acceptedCount > 0) {
      return finishDelivery(claim, 'accepted', 'fcm_accepted', acceptedCount, failedCount);
    }
    if (failedCount > 0) {
      return finishDelivery(claim, 'failed', 'send_failed', 0, failedCount);
    }
    if (becameDisabled) {
      return finishDelivery(claim, 'disabled', 'recipient_or_preferences_inactive');
    }
    return finishDelivery(claim, 'no_device', 'no_current_registration');
  } catch (_) {
    return finishDelivery(claim, 'failed', 'delivery_failed');
  }
}

async function deliverNotification(uid, notificationId, options) {
  return deliverOwnedNotification(uid, notificationId, 'clinical', options);
}

async function deliverAdminNotification(uid, notificationId, options) {
  return deliverOwnedNotification(uid, notificationId, 'admin', options);
}

module.exports = {
  installationIdFrom,
  deviceKeyFor,
  deliveryKeyFor,
  genericPushMessage,
  registerDevice,
  registerAdminDevice,
  unregisterDevice,
  deliverNotification,
  deliverAdminNotification,
};
