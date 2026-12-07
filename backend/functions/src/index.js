const { getApps, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { onCall } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const { processGeminiMessageWithRetries } = require('./gemini_message_review');
const { createCounsellorAccount } = require('./create_counsellor');
const { setAccountStatusCallable } = require('./set_account_status');
const { onDocumentCreated, onDocumentWritten } = require('firebase-functions/v2/firestore');
const { saveDailyMood } = require('./save_daily_mood');
const { completeStudentProfile } = require('./complete_student_profile');
const { reviewAlert } = require('./risk_alerts');
const { registerDevice, registerAdminDevice, unregisterDevice, deliverNotification, deliverAdminNotification } = require('./push_notifications');
const { processAdminAccountEvent, processAdminResourceEvent } = require('./admin_notifications');
const { requestSession, respondToSession } = require('./sessions');
const {
  openConversation,
  markConversationRead,
  processMessage,
  syncCounsellorDirectory,
} = require('./messaging');

if (getApps().length === 0) {
  initializeApp();
}

const geminiApiKey = defineSecret('GEMINI_API_KEY');
const geminiSecrets = [];
if (process.env.GEMINI_ENABLED === 'true') {
  geminiSecrets.push(geminiApiKey);
}

exports.completeStudentProfile = onCall(
  { region: 'us-central1' },
  completeStudentProfile,
);

exports.saveDailyMood = onCall({ region: 'us-central1' }, saveDailyMood);

exports.openConversation = onCall({ region: 'us-central1' }, openConversation);
exports.markConversationRead = onCall({ region: 'us-central1' }, markConversationRead);
exports.reviewAlert = onCall({ region: 'us-central1' }, reviewAlert);
exports.registerDevice = onCall({ region: 'us-central1' }, registerDevice);
exports.registerAdminDevice = onCall({ region: 'us-central1' }, registerAdminDevice);
exports.unregisterDevice = onCall({ region: 'us-central1' }, unregisterDevice);
exports.requestSession = onCall({ region: 'us-central1' }, requestSession);
exports.respondToSession = onCall({ region: 'us-central1' }, respondToSession);

exports.onNotificationCreated = onDocumentCreated(
  { document: 'userNotifications/{uid}/items/{notificationId}', region: 'us-central1', retry: true },
  async (event) => {
    await deliverNotification(event.params.uid, event.params.notificationId);
  },
);

exports.onAdminNotificationCreated = onDocumentCreated(
  { document: 'adminNotifications/{uid}/items/{notificationId}', region: 'us-central1', retry: true },
  async (event) => {
    await deliverAdminNotification(event.params.uid, event.params.notificationId);
  },
);

exports.onAdminAccountActivityCreated = onDocumentCreated(
  { document: 'accountActivity/{activityId}', region: 'us-central1', retry: true },
  async (event) => { await processAdminAccountEvent(event.params.activityId); },
);

exports.onAdminResourceWritten = onDocumentWritten(
  { document: 'supportResources/{resourceId}', region: 'us-central1', retry: true },
  async (event) => {
    if (event.data) await processAdminResourceEvent(event.params.resourceId, event.id);
  },
);

exports.onMessageCreated = onDocumentCreated(
  {
    document: 'conversations/{conversationId}/messages/{messageId}',
    region: 'us-central1',
    retry: true,
  },
  async (event) => {
    await processMessage(event.params.conversationId, event.params.messageId);
  },
);

exports.onGeminiMessageCreated = onDocumentCreated(
  {
    document: 'conversations/{conversationId}/messages/{messageId}',
    region: 'us-central1',
    retry: true,
    timeoutSeconds: 120,
    maxInstances: 3,
    concurrency: 1,
    secrets: geminiSecrets,
  },
  async (event) => {
    if (process.env.GEMINI_ENABLED !== 'true') return;
    await processGeminiMessageWithRetries(event.params.conversationId, event.params.messageId, {
      apiKey: geminiApiKey.value(),
    });
  },
);

exports.syncCounsellorDirectory = onDocumentWritten(
  { document: 'userProfiles/{uid}', region: 'us-central1', retry: true },
  async (event) => {
    await syncCounsellorDirectory(event.params.uid);
  },
);

exports.createCounsellor = onCall({ region: 'asia-south1' }, (request) =>
  createCounsellorAccount(request, getAuth(), getFirestore()),
);

exports.setAccountStatus = setAccountStatusCallable;
