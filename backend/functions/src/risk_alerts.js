const { createHash } = require('node:crypto');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { readDocumentId, requireActiveUser } = require('./access');
const { findRiskKeyword } = require('./find_risk_keyword');

function messageKeyFor(conversationId, messageId) {
  return createHash('sha256').update(JSON.stringify([conversationId, messageId])).digest('hex');
}

function decidePrototypeFlag(text, settings) {
  if (!settings) {
    return { status: 'not_configured', detectorVersion: null };
  }
  if (settings.enabled === false) {
    return { status: 'disabled', detectorVersion: null };
  }
  if (settings.enabled !== true || typeof settings.detectorVersion !== 'string'
    || settings.detectorVersion.trim().length === 0
    || settings.detectorVersion.length > 80
    || !Array.isArray(settings.keywords)
    || settings.keywords.length === 0 || settings.keywords.length > 100) {
    return { status: 'configuration_error', detectorVersion: null };
  }
  for (const keyword of settings.keywords) {
    if (typeof keyword !== 'string' || keyword.trim().length === 0 || keyword.length > 200) {
      return { status: 'configuration_error', detectorVersion: null };
    }
  }

  let status = 'no_match';
  if (findRiskKeyword(text, settings.keywords) !== null) {
    status = 'matched';
  }
  return { status, detectorVersion: settings.detectorVersion.trim() };
}

function notificationData(type, conversationId, alertId = null) {
  let title = 'New support message';
  let body = 'Sign in to view a support update.';
  if (type === 'alert') {
    title = 'Review requested';
    body = 'Sign in to review a support update.';
  } else if (type === 'session') {
    title = 'Session update';
  }
  return {
    title,
    body,
    type,
    conversationId,
    alertId,
    createdAt: FieldValue.serverTimestamp(),
    isRead: false,
    pushStatus: 'pending',
  };
}

async function reviewAlert(request) {
  const user = await requireActiveUser(request, 'counsellor');
  const alertId = readDocumentId(request.data, 'alertId');
  const status = request.data.status;
  if (status !== 'acknowledged' && status !== 'reviewed') {
    throw new HttpsError('invalid-argument', 'Choose acknowledged or reviewed.');
  }
  let reviewNote = request.data.reviewNote;
  if (reviewNote === undefined) {
    reviewNote = '';
  }
  if (typeof reviewNote !== 'string' || reviewNote.length > 2000) {
    throw new HttpsError('invalid-argument', 'Keep the review note within 2000 characters.');
  }
  reviewNote = reviewNote.trim();

  const firestore = getFirestore();
  const reference = firestore.collection('riskAlerts').doc(alertId);
  return firestore.runTransaction(async (transaction) => {
    const alertSnapshot = await transaction.get(reference);
    const profileSnapshot = await transaction.get(firestore.collection('userProfiles').doc(user.uid));
    const profile = profileSnapshot.data();
    if (!alertSnapshot.exists) {
      throw new HttpsError('not-found', 'This review request is not available.');
    }
    const alert = alertSnapshot.data();
    if (alert.counsellorId !== user.uid || profile?.role !== 'counsellor'
      || profile.status !== 'active') {
      throw new HttpsError('permission-denied', 'Only the assigned counsellor can review this request.');
    }
    if (alert.status === status) {
      return { status, updated: false };
    }
    if ((status === 'acknowledged' && alert.status !== 'new')
      || (status === 'reviewed' && alert.status !== 'acknowledged')) {
      throw new HttpsError('failed-precondition', 'Review must move from new to acknowledged, then reviewed.');
    }

    const changes = { status, reviewNote };
    if (status === 'acknowledged') {
      changes.acknowledgedAt = FieldValue.serverTimestamp();
      changes.acknowledgedBy = user.uid;
    } else {
      changes.reviewedAt = FieldValue.serverTimestamp();
      changes.reviewedBy = user.uid;
    }
    transaction.update(reference, changes);
    return { status, updated: true };
  });
}

module.exports = { messageKeyFor, decidePrototypeFlag, notificationData, reviewAlert };
