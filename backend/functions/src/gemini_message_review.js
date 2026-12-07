const { randomUUID } = require('node:crypto');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore, Timestamp } = require('firebase-admin/firestore');
const { analyzeMessage, GEMINI_REVIEW_REASONS, PROMPT_VERSION } = require('./gemini_analysis');
const { messageKeyFor, notificationData } = require('./risk_alerts');

const maximumAttempts = 3;
const reservationDurationMs = 60000;

function readGeminiSettings(environment = process.env) {
  const projectId = environment.GCLOUD_PROJECT || environment.GOOGLE_CLOUD_PROJECT || '';
  const loopbackAddress = /^(127\.0\.0\.1|localhost):[1-9][0-9]{0,4}$/;
  const syntheticStudentIds = (environment.GEMINI_SYNTHETIC_STUDENT_IDS || '')
    .split(',').map((value) => value.trim()).filter((value) => value.length > 0);
  const maxRequestsPerDay = Number(environment.GEMINI_MAX_REQUESTS_PER_DAY || '50');
  return {
    enabled: environment.GEMINI_ENABLED === 'true',
    syntheticEnvironment: projectId.startsWith('demo-')
      && environment.FUNCTIONS_EMULATOR === 'true'
      && loopbackAddress.test(environment.FIRESTORE_EMULATOR_HOST || '')
      && loopbackAddress.test(environment.FIREBASE_AUTH_EMULATOR_HOST || ''),
    projectId,
    syntheticStudentIds,
    model: environment.GEMINI_MODEL || '',
    maxRequestsPerDay,
    validLimit: Number.isInteger(maxRequestsPerDay)
      && maxRequestsPerDay >= 1 && maxRequestsPerDay <= 1000,
  };
}

function activeParticipants(student, counsellor) {
  return student?.role === 'student' && student.status === 'active'
    && counsellor?.role === 'counsellor' && counsellor.status === 'active';
}

function retryError(retryAfterMs = 2000) {
  const error = new Error('Message review is pending. Retry this event.');
  error.code = 'review_pending';
  error.retryAfterMs = retryAfterMs;
  return error;
}

async function reserveReview(firestore, conversationId, messageId, settings) {
  const conversationReference = firestore.collection('conversations').doc(conversationId);
  const messageReference = conversationReference.collection('messages').doc(messageId);
  const key = messageKeyFor(conversationId, messageId);
  const processingReference = firestore.collection('geminiProcessing').doc(key);
  const day = new Date().toISOString().slice(0, 10);
  const quotaReference = firestore.collection('geminiUsage').doc(day);
  return firestore.runTransaction(async (transaction) => {
    const conversation = (await transaction.get(conversationReference)).data();
    const message = (await transaction.get(messageReference)).data();
    const previous = (await transaction.get(processingReference)).data();
    if (previous && ['completed', 'failed', 'skipped'].includes(previous.status)) {
      return { reserved: false, status: previous.status };
    }
    if (!conversation || !message || message.senderId !== conversation.studentId
      || !settings.syntheticStudentIds.includes(conversation.studentId)
      || typeof message.text !== 'string' || !message.text.trim()
      || message.text.length > 4000 || !(message.sentAt instanceof Timestamp)) {
      return { reserved: false, status: 'not_applicable' };
    }
    const student = (await transaction.get(
      firestore.collection('userProfiles').doc(conversation.studentId),
    )).data();
    const counsellor = (await transaction.get(
      firestore.collection('userProfiles').doc(conversation.counsellorId),
    )).data();
    if (!activeParticipants(student, counsellor)) {
      return { reserved: false, status: 'participant_inactive' };
    }
    const now = Date.now();
    if ((previous?.leaseUntil instanceof Timestamp && previous.leaseUntil.toMillis() > now)
      || (previous?.retryAt instanceof Timestamp && previous.retryAt.toMillis() > now)) {
      const nextAttempt = Math.max(previous.leaseUntil?.toMillis() || 0,
        previous.retryAt?.toMillis() || 0);
      return { reserved: false, status: 'pending', retryAfterMs: nextAttempt - now + 100 };
    }
    const usage = (await transaction.get(quotaReference)).data();
    const attempts = previous?.attempts || 0;
    let failureCode = null;
    if (attempts >= maximumAttempts) {
      failureCode = 'attempts_exhausted';
    } else if (!settings.validLimit || !settings.model) {
      failureCode = 'configuration_error';
    } else if ((usage?.requestCount || 0) >= settings.maxRequestsPerDay) {
      failureCode = 'daily_limit';
    }
    let nextAttempts = attempts;
    if (!failureCode) {
      nextAttempts += 1;
      transaction.set(quotaReference, {
        requestCount: (usage?.requestCount || 0) + 1,
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    const leaseId = randomUUID();
    transaction.set(processingReference, {
      conversationId, messageId, status: 'pending', attempts: nextAttempts,
      leaseId, leaseUntil: Timestamp.fromMillis(now + reservationDurationMs),
      retryAt: null, errorCode: null, model: settings.model,
      promptVersion: PROMPT_VERSION, updatedAt: FieldValue.serverTimestamp(),
    });
    return {
      reserved: true, key, leaseId, attempts: nextAttempts, failureCode,
      conversationId, messageId, studentId: conversation.studentId,
      counsellorId: conversation.counsellorId, text: message.text,
    };
  });
}

async function finishReview(firestore, reservation, result, failureCode, retryable) {
  const processingReference = firestore.collection('geminiProcessing').doc(reservation.key);
  const conversationReference = firestore.collection('conversations').doc(reservation.conversationId);
  const alertReference = firestore.collection('riskAlerts').doc(reservation.key);
  const notificationReference = firestore.collection('userNotifications').doc(reservation.counsellorId)
    .collection('items').doc(`alert-${reservation.key}`);
  return firestore.runTransaction(async (transaction) => {
    const receipt = (await transaction.get(processingReference)).data();
    if (receipt?.status !== 'pending' || receipt.leaseId !== reservation.leaseId) {
      return { status: 'superseded' };
    }
    const conversation = (await transaction.get(conversationReference)).data();
    const message = (await transaction.get(
      conversationReference.collection('messages').doc(reservation.messageId),
    )).data();
    const student = (await transaction.get(
      firestore.collection('userProfiles').doc(reservation.studentId),
    )).data();
    const counsellor = (await transaction.get(
      firestore.collection('userProfiles').doc(reservation.counsellorId),
    )).data();
    const stillEligible = activeParticipants(student, counsellor)
      && conversation?.studentId === reservation.studentId
      && conversation?.counsellorId === reservation.counsellorId
      && message?.senderId === reservation.studentId && message.text === reservation.text;
    if (!stillEligible || failureCode === 'participant_inactive') {
      transaction.update(processingReference, {
        status: 'skipped', errorCode: 'participant_or_message_changed',
        leaseUntil: null, updatedAt: FieldValue.serverTimestamp(),
      });
      return { status: 'skipped' };
    }
    if (failureCode && retryable && reservation.attempts < maximumAttempts) {
      transaction.update(processingReference, {
        status: 'pending', errorCode: failureCode, leaseUntil: null,
        retryAt: Timestamp.fromMillis(Date.now() + 2000 * reservation.attempts),
        updatedAt: FieldValue.serverTimestamp(),
      });
      return { status: 'pending' };
    }
    const needsReview = Boolean(failureCode) || result.needsReview;
    let alert;
    let notification;
    if (needsReview) {
      alert = await transaction.get(alertReference);
      notification = await transaction.get(notificationReference);
    }
    if (needsReview && !alert.exists) {
      let reason = 'Automated review unavailable. Human review required.';
      if (!failureCode) {
        reason = GEMINI_REVIEW_REASONS[result.reasonCode];
      }
      transaction.create(alertReference, {
        conversationId: reservation.conversationId, messageId: reservation.messageId,
        counsellorId: reservation.counsellorId, studentAlias: conversation.studentAlias,
        reason, status: 'new', createdAt: FieldValue.serverTimestamp(),
        acknowledgedAt: null, reviewedAt: null, acknowledgedBy: null, reviewedBy: null,
        reviewNote: '', detectorVersion: `${PROMPT_VERSION}:${receipt.model}`,
      });
    }
    if (needsReview && !notification.exists) {
      transaction.create(notificationReference,
        notificationData('alert', reservation.conversationId, reservation.key));
    }
    let status = 'completed';
    if (failureCode) status = 'failed';
    transaction.update(processingReference, {
      status, needsReview, reasonCode: result?.reasonCode || null,
      errorCode: failureCode, leaseUntil: null, retryAt: null,
      updatedAt: FieldValue.serverTimestamp(),
    });
    return { status, needsReview };
  });
}

async function processGeminiMessage(conversationId, messageId, options = {}) {
  const settings = readGeminiSettings(options.environment);
  if (!settings.enabled) return { status: 'disabled' };
  if (!settings.syntheticEnvironment) return { status: 'synthetic_only' };
  const firestore = options.firestore || getFirestore();
  if (firestore.projectId !== settings.projectId) return { status: 'synthetic_only' };
  const reservation = await reserveReview(firestore, conversationId, messageId, settings);
  if (!reservation.reserved) {
    if (reservation.status === 'pending') throw retryError(reservation.retryAfterMs);
    return { status: reservation.status };
  }
  let result = null;
  let failureCode = reservation.failureCode;
  let retryable = false;
  if (!failureCode) {
    try {
      const auth = options.auth || getAuth();
      const accounts = await auth.getUsers([
        { uid: reservation.studentId }, { uid: reservation.counsellorId },
      ]);
      if (accounts.notFound.length > 0 || accounts.users.length !== 2
        || accounts.users.some((user) => user.disabled || user.customClaims?.admin === true)) {
        failureCode = 'participant_inactive';
      } else {
        const analyze = options.analyze || analyzeMessage;
        result = await analyze(reservation.text, { apiKey: options.apiKey, model: settings.model });
      }
    } catch (error) {
      // Store only our fixed error codes; provider error bodies may contain private input.
      const allowedCodes = ['invalid_input', 'configuration_error', 'blocked', 'invalid_response',
        'timeout', 'network_error', 'quota_exceeded', 'service_unavailable', 'request_rejected'];
      failureCode = allowedCodes.includes(error.code) ? error.code : 'analysis_unavailable';
      retryable = error.retryable === true || failureCode === 'analysis_unavailable';
    }
  }
  const outcome = await finishReview(firestore, reservation, result, failureCode, retryable);
  if (outcome.status === 'pending') throw retryError();
  return outcome;
}

async function processGeminiMessageWithRetries(conversationId, messageId, options = {}) {
  const deadline = Date.now() + 100000;
  while (true) {
    try {
      return await processGeminiMessage(conversationId, messageId, options);
    } catch (error) {
      if (error.code !== 'review_pending') throw error;
      const delayMs = Math.max(100, error.retryAfterMs);
      if (Date.now() + delayMs >= deadline) throw retryError();
      // The Functions emulator does not redeliver failed events.
      await new Promise((resolve) => setTimeout(resolve, delayMs));
    }
  }
}

module.exports = { readGeminiSettings, processGeminiMessage, processGeminiMessageWithRetries };
