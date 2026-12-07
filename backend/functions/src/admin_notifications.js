const { createHash } = require('node:crypto');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { activeAdminAccount, isActiveAdmin } = require('./admin_access');

function validOpaqueId(value, maximumLength) {
  return typeof value === 'string' && value.length > 0 && value.length <= maximumLength
    && !value.includes('/') && value !== '.' && value !== '..';
}

function adminEventIdFor(type, targetId, eventId) {
  if (!['account', 'resource'].includes(type) || !validOpaqueId(targetId, 1500)
    || typeof eventId !== 'string' || eventId.length === 0 || eventId.length > 1024) {
    throw new TypeError('Provide a valid administrative event identity.');
  }
  return createHash('sha256').update(JSON.stringify([type, targetId, eventId])).digest('hex');
}

function adminNotificationData(type, targetId) {
  return {
    title: 'MindCare update',
    body: 'Open MindCare to view an administrative update.',
    type,
    targetId,
    createdAt: FieldValue.serverTimestamp(),
    isRead: false,
    pushStatus: 'pending',
  };
}

async function notifyAdminEvent(type, targetId, eventId, { auth = getAuth(), firestore = getFirestore() } = {}) {
  const notificationId = adminEventIdFor(type, targetId, eventId);
  let pageToken;
  let createdCount = 0;
  do {
    const page = await auth.listUsers(1000, pageToken);
    for (const listedAccount of page.users) {
      if (!isActiveAdmin(listedAccount)) continue;
      const account = await activeAdminAccount(listedAccount.uid, auth);
      if (!account) continue;
      const reference = firestore.collection('adminNotifications').doc(account.uid)
        .collection('items').doc(notificationId);
      const created = await firestore.runTransaction(async (transaction) => {
        if ((await transaction.get(reference)).exists) return false;
        transaction.create(reference, adminNotificationData(type, targetId));
        return true;
      });
      if (created) createdCount += 1;
    }
    pageToken = page.pageToken;
  } while (pageToken);
  return { notificationId, createdCount };
}

async function processAdminAccountEvent(activityId) {
  if (!validOpaqueId(activityId, 1500)) return { status: 'ignored' };
  const snapshot = await getFirestore().collection('accountActivity').doc(activityId).get();
  const activity = snapshot.data();
  if (!activity || !['counsellorCreated', 'accountEnabled', 'accountDisabled'].includes(activity.action)
    || !validOpaqueId(activity.accountUid, 128)) {
    return { status: 'ignored' };
  }
  return notifyAdminEvent('account', activity.accountUid, activityId);
}

async function processAdminResourceEvent(resourceId, eventId) {
  if (!validOpaqueId(resourceId, 1500) || typeof eventId !== 'string'
    || eventId.length === 0 || eventId.length > 1024) {
    return { status: 'ignored' };
  }
  // The event identity distinguishes later edits/deletes without copying resource text.
  return notifyAdminEvent('resource', resourceId, eventId);
}

module.exports = {
  adminEventIdFor, adminNotificationData, notifyAdminEvent,
  processAdminAccountEvent, processAdminResourceEvent,
};
