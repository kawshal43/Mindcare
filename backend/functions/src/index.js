const { getApps, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { onCall } = require('firebase-functions/v2/https');
const { createCounsellorAccount } = require('./create_counsellor');
const { setAccountStatusCallable } = require('./set_account_status');
const { onDocumentCreated, onDocumentWritten } = require('firebase-functions/v2/firestore');
const { saveDailyMood } = require('./save_daily_mood');
const { completeStudentProfile } = require('./complete_student_profile');
const { reviewAlert } = require('./risk_alerts');
const { registerDevice, unregisterDevice, deliverNotification } = require('./push_notifications');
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

exports.completeStudentProfile = onCall(
  { region: 'us-central1' },
  completeStudentProfile,
);

exports.saveDailyMood = onCall({ region: 'us-central1' }, saveDailyMood);

exports.openConversation = onCall({ region: 'us-central1' }, openConversation);
exports.markConversationRead = onCall({ region: 'us-central1' }, markConversationRead);
exports.reviewAlert = onCall({ region: 'us-central1' }, reviewAlert);
exports.registerDevice = onCall({ region: 'us-central1' }, registerDevice);
exports.unregisterDevice = onCall({ region: 'us-central1' }, unregisterDevice);
exports.requestSession = onCall({ region: 'us-central1' }, requestSession);
exports.respondToSession = onCall({ region: 'us-central1' }, respondToSession);

exports.onNotificationCreated = onDocumentCreated(
  { document: 'userNotifications/{uid}/items/{notificationId}', region: 'us-central1', retry: true },
  async (event) => {
    await deliverNotification(event.params.uid, event.params.notificationId);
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
