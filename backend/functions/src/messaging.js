const { createHash } = require('node:crypto');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore, Timestamp } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { readDocumentId, requireActiveUser } = require('./access');
const { messageKeyFor, decidePrototypeFlag, notificationData } = require('./risk_alerts');

function conversationIdFor(studentId, counsellorId) {
  return createHash('sha256').update(JSON.stringify([studentId, counsellorId])).digest('hex');
}

function compareTimestamps(first, second) {
  if (first.seconds !== second.seconds) {
    if (first.seconds > second.seconds) {
      return 1;
    }
    return -1;
  }
  if (first.nanoseconds !== second.nanoseconds) {
    if (first.nanoseconds > second.nanoseconds) {
      return 1;
    }
    return -1;
  }
  return 0;
}

function participantReadField(conversation, uid, profile) {
  if (profile?.status !== 'active') {
    throw new HttpsError('permission-denied', 'This account cannot access the conversation.');
  }
  if (profile.role === 'student' && conversation.studentId === uid) {
    return 'studentReadAt';
  }
  if (profile.role === 'counsellor' && conversation.counsellorId === uid) {
    return 'counsellorReadAt';
  }
  throw new HttpsError('permission-denied', 'This account cannot access the conversation.');
}

async function openConversation(request) {
  const user = await requireActiveUser(request, 'student');
  const counsellorId = readDocumentId(request.data, 'counsellorId');
  let counsellorAccount;
  try {
    counsellorAccount = await getAuth().getUser(counsellorId);
  } catch (_) {
    throw new HttpsError('failed-precondition', 'This counsellor is not available.');
  }
  if (counsellorAccount.disabled || counsellorAccount.customClaims?.admin === true) {
    throw new HttpsError('failed-precondition', 'This counsellor is not available.');
  }

  const firestore = getFirestore();
  const conversationId = conversationIdFor(user.uid, counsellorId);
  const conversationReference = firestore.collection('conversations').doc(conversationId);
  return firestore.runTransaction(async (transaction) => {
    const studentSnapshot = await transaction.get(
      firestore.collection('userProfiles').doc(user.uid),
    );
    const counsellorSnapshot = await transaction.get(
      firestore.collection('userProfiles').doc(counsellorId),
    );
    const conversationSnapshot = await transaction.get(conversationReference);
    const student = studentSnapshot.data();
    const counsellor = counsellorSnapshot.data();
    if (student?.role !== 'student' || student.status !== 'active') {
      throw new HttpsError('permission-denied', 'This account cannot start a conversation.');
    }
    if (counsellor?.role !== 'counsellor' || counsellor.status !== 'active') {
      throw new HttpsError('failed-precondition', 'This counsellor is not available.');
    }

    if (conversationSnapshot.exists) {
      const existing = conversationSnapshot.data();
      if (existing.studentId !== user.uid || existing.counsellorId !== counsellorId) {
        throw new HttpsError('failed-precondition', 'This conversation needs administrator review.');
      }
      return { conversationId };
    }

    let studentAlias = `Student ${conversationId.slice(0, 6).toUpperCase()}`;
    if (student.anonymousChat === false) {
      studentAlias = student.displayName;
    }
    transaction.create(conversationReference, {
      studentId: user.uid,
      counsellorId,
      studentAlias,
      counsellorName: counsellor.displayName,
      lastMessage: '',
      lastSenderId: '',
      lastMessageId: '',
      lastMessageAt: FieldValue.serverTimestamp(),
      studentReadAt: null,
      counsellorReadAt: null,
    });
    return { conversationId };
  });
}

async function markConversationRead(request) {
  const user = await requireActiveUser(request);
  const conversationId = readDocumentId(request.data, 'conversationId');
  let messageId;
  if (request.data.messageId !== undefined) {
    messageId = readDocumentId(request.data, 'messageId');
  }
  const firestore = getFirestore();
  const reference = firestore.collection('conversations').doc(conversationId);
  return firestore.runTransaction(async (transaction) => {
    const conversationSnapshot = await transaction.get(reference);
    if (!conversationSnapshot.exists) {
      throw new HttpsError('not-found', 'This conversation is not available.');
    }
    const profileSnapshot = await transaction.get(
      firestore.collection('userProfiles').doc(user.uid),
    );
    const conversation = conversationSnapshot.data();
    const readField = participantReadField(conversation, user.uid, profileSnapshot.data());
    let readAt = conversation.lastMessageAt;
    if (messageId) {
      const messageSnapshot = await transaction.get(reference.collection('messages').doc(messageId));
      if (!messageSnapshot.exists) {
        throw new HttpsError('not-found', 'This message is not available.');
      }
      readAt = messageSnapshot.data().sentAt;
    }
    if (!(readAt instanceof Timestamp)) {
      throw new HttpsError('failed-precondition', 'Wait for the message to finish sending.');
    }
    const existingReadAt = conversation[readField];
    if (existingReadAt instanceof Timestamp && compareTimestamps(existingReadAt, readAt) >= 0) {
      return { updated: false };
    }
    transaction.update(reference, { [readField]: readAt });
    return { updated: true };
  });
}

async function processMessage(conversationId, messageId) {
  const firestore = getFirestore();
  const reference = firestore.collection('conversations').doc(conversationId);
  return firestore.runTransaction(async (transaction) => {
    const conversationSnapshot = await transaction.get(reference);
    const messageSnapshot = await transaction.get(reference.collection('messages').doc(messageId));
    if (!conversationSnapshot.exists || !messageSnapshot.exists) {
      return { updated: false };
    }
    const conversation = conversationSnapshot.data();
    const message = messageSnapshot.data();
    if (!(message.sentAt instanceof Timestamp) || typeof message.text !== 'string'
      || message.text.trim().length === 0 || message.text.length > 4000
      || ![conversation.studentId, conversation.counsellorId].includes(message.senderId)) {
      return { updated: false };
    }

    let isNewer = true;
    if (conversation.lastMessageAt instanceof Timestamp) {
      const comparison = compareTimestamps(message.sentAt, conversation.lastMessageAt);
      isNewer = comparison > 0
        || (comparison === 0 && messageId > (conversation.lastMessageId || ''));
    }
    const messageKey = messageKeyFor(conversationId, messageId);
    const processingReference = firestore.collection('messageProcessing').doc(messageKey);
    const processingSnapshot = await transaction.get(processingReference);
    let recipientId = conversation.studentId;
    if (message.senderId === conversation.studentId) {
      recipientId = conversation.counsellorId;
    }
    const notificationReference = firestore.collection('userNotifications').doc(recipientId)
      .collection('items').doc(`message-${messageKey}`);
    const alertReference = firestore.collection('riskAlerts').doc(messageKey);
    const alertNotificationReference = firestore.collection('userNotifications').doc(conversation.counsellorId)
      .collection('items').doc(`alert-${messageKey}`);
    let decision = { status: 'not_applicable', detectorVersion: null };
    let notificationSnapshot;
    let alertSnapshot;
    let alertNotificationSnapshot;
    if (!processingSnapshot.exists) {
      if (message.senderId === conversation.studentId) {
        const settingsSnapshot = await transaction.get(firestore.collection('riskSettings').doc('prototype'));
        decision = decidePrototypeFlag(message.text, settingsSnapshot.data());
      }
      notificationSnapshot = await transaction.get(notificationReference);
      if (decision.status === 'matched') {
        alertSnapshot = await transaction.get(alertReference);
        alertNotificationSnapshot = await transaction.get(alertNotificationReference);
      }
    }

    if (isNewer) {
      transaction.update(reference, {
        lastMessage: message.text.slice(0, 160),
        lastSenderId: message.senderId,
        lastMessageId: messageId,
        lastMessageAt: message.sentAt,
      });
    }
    if (!processingSnapshot.exists) {
      if (!notificationSnapshot.exists) {
        transaction.create(notificationReference, notificationData('message', conversationId));
      }
      if (decision.status === 'matched') {
        if (!alertSnapshot.exists) {
          transaction.create(alertReference, {
            conversationId,
            messageId,
            counsellorId: conversation.counsellorId,
            studentAlias: conversation.studentAlias,
            reason: 'Prototype keyword flag',
            status: 'new',
            createdAt: FieldValue.serverTimestamp(),
            acknowledgedAt: null,
            reviewedAt: null,
            acknowledgedBy: null,
            reviewedBy: null,
            reviewNote: '',
            detectorVersion: decision.detectorVersion,
          });
        }
        if (!alertNotificationSnapshot.exists) {
          transaction.create(
            alertNotificationReference,
            notificationData('alert', conversationId, messageKey),
          );
        }
      }
      transaction.create(processingReference, {
        conversationId,
        messageId,
        status: decision.status,
        detectorVersion: decision.detectorVersion,
        processedAt: FieldValue.serverTimestamp(),
      });
    }
    return { updated: isNewer };
  });
}

async function syncCounsellorDirectory(uid) {
  const firestore = getFirestore();
  const directoryReference = firestore.collection('counsellorDirectory').doc(uid);
  await firestore.runTransaction(async (transaction) => {
    // Read the current profile so an older trigger cannot restore stale availability.
    const profileSnapshot = await transaction.get(firestore.collection('userProfiles').doc(uid));
    const profile = profileSnapshot.data();
    const adminDirectory = firestore.collection('accountDirectory').doc(uid);
    const adminRecord = (await transaction.get(adminDirectory)).data();
    if (adminRecord && profile && adminRecord.role === profile.role &&
        typeof profile.displayName === 'string' && profile.displayName.trim() &&
        adminRecord.fullName !== profile.displayName) {
      transaction.update(adminDirectory, { fullName: profile.displayName });
    }
    if (profile?.role !== 'counsellor'
      || !['active', 'disabled'].includes(profile.status)
      || typeof profile.displayName !== 'string'
      || typeof profile.isOnDuty !== 'boolean'
      || !Number.isInteger(profile.workingStartMinutes)
      || !Number.isInteger(profile.workingEndMinutes)
      || profile.workingStartMinutes < 0
      || profile.workingEndMinutes > 1440
      || profile.workingStartMinutes >= profile.workingEndMinutes) {
      transaction.delete(directoryReference);
      return;
    }

    transaction.set(directoryReference, {
      displayName: profile.displayName,
      status: profile.status,
      isOnDuty: profile.status === 'active' && profile.isOnDuty,
      workingStartMinutes: profile.workingStartMinutes,
      workingEndMinutes: profile.workingEndMinutes,
    });
  });
}

module.exports = {
  conversationIdFor,
  openConversation,
  markConversationRead,
  processMessage,
  syncCounsellorDirectory,
};
