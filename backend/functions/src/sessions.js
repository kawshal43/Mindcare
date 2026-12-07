const { createHash } = require('node:crypto');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore, Timestamp } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { readDocumentId, requireActiveUser } = require('./access');
const { notificationData } = require('./risk_alerts');

const minuteMs = 60 * 1000;
const campusOffsetMinutes = 330;
const sessionDurationMinutes = 30;

function sessionIdFor(studentId, requestId) {
  return createHash('sha256').update(JSON.stringify([studentId, requestId])).digest('hex');
}

function readSessionMode(value) {
  if (value === undefined) return 'unspecified';
  if (!['online', 'campus', 'unspecified'].includes(value)) {
    throw new HttpsError('invalid-argument', 'Choose an online or campus session.');
  }
  return value;
}

function readMeetingDetails(value) {
  if (value === undefined) return '';
  if (typeof value !== 'string' || value.length > 500) {
    throw new HttpsError('invalid-argument', 'Keep meeting details within 500 characters.');
  }
  return value.trim();
}

function checkFields(data, allowedFields) {
  if (!data || typeof data !== 'object' || Array.isArray(data)) {
    throw new HttpsError('invalid-argument', 'Provide the session details.');
  }
  for (const field of Object.keys(data)) {
    if (!allowedFields.includes(field)) {
      throw new HttpsError('invalid-argument', 'Unexpected session details were supplied.');
    }
  }
}

function parseUtcStart(value) {
  if (typeof value !== 'string'
    || !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?Z$/.test(value)) {
    throw new HttpsError('invalid-argument', 'Provide the session time as a UTC timestamp.');
  }
  const date = new Date(value);
  if (Number.isNaN(date.getTime()) || date.toISOString().slice(0, 19) !== value.slice(0, 19)
    || date.getUTCSeconds() !== 0 || date.getUTCMilliseconds() !== 0
    || /\.\d*[1-9]/.test(value)) {
    throw new HttpsError('invalid-argument', 'Choose a valid session time in whole minutes.');
  }
  return Timestamp.fromDate(date);
}

function campusDateFor(start) {
  const campusDate = new Date(start.toMillis() + campusOffsetMinutes * minuteMs);
  return campusDate.toISOString().slice(0, 10);
}

function validateCampusSlot(start, counsellor, nowMs = Date.now()) {
  const startMs = start.toMillis();
  const campusDate = new Date(startMs + campusOffsetMinutes * minuteMs);
  const weekday = campusDate.getUTCDay();
  const startMinutes = campusDate.getUTCHours() * 60 + campusDate.getUTCMinutes();
  if (startMs <= nowMs || startMs > nowMs + 365 * 24 * 60 * minuteMs) {
    throw new HttpsError('failed-precondition', 'Choose a future time within the next 365 days.');
  }
  if (weekday === 0 || weekday === 6) {
    throw new HttpsError('failed-precondition', 'Choose a Monday to Friday campus date.');
  }
  if (counsellor.isOnDuty !== true
    || !Number.isInteger(counsellor.workingStartMinutes)
    || !Number.isInteger(counsellor.workingEndMinutes)
    || counsellor.workingStartMinutes < 0 || counsellor.workingEndMinutes > 1440
    || counsellor.workingStartMinutes >= counsellor.workingEndMinutes
    || startMinutes < counsellor.workingStartMinutes
    || startMinutes + sessionDurationMinutes > counsellor.workingEndMinutes) {
    throw new HttpsError('failed-precondition', 'Choose a time within this counsellor\'s available hours.');
  }
  return {
    date: campusDateFor(start),
    start,
    end: Timestamp.fromMillis(startMs + sessionDurationMinutes * minuteMs),
  };
}

async function requireActiveCounterpart(uid) {
  let account;
  try {
    account = await getAuth().getUser(uid);
  } catch (error) {
    if (error.code === 'auth/user-not-found') {
      throw new HttpsError('failed-precondition', 'The other participant is not available.');
    }
    throw new HttpsError('unavailable', 'Could not verify availability. Please retry.');
  }
  if (account.disabled || account.customClaims?.admin === true) {
    throw new HttpsError('failed-precondition', 'The other participant is not available.');
  }
}

function createSessionNotification(transaction, recipientId, sessionId, conversationId, revision) {
  const key = createHash('sha256').update(JSON.stringify([sessionId, revision])).digest('hex');
  const reference = getFirestore().collection('userNotifications').doc(recipientId)
    .collection('items').doc(`session-${key}`);
  const notification = notificationData('session', conversationId);
  notification.sessionId = sessionId;
  transaction.create(reference, notification);
}

async function requestSession(request) {
  const user = await requireActiveUser(request, 'student');
  checkFields(request.data, ['conversationId', 'requestId', 'requestedStart', 'topic', 'sessionMode']);
  const conversationId = readDocumentId(request.data, 'conversationId');
  const requestId = request.data.requestId;
  if (typeof requestId !== 'string' || !/^[A-Za-z0-9]{20}$/.test(requestId)) {
    throw new HttpsError('invalid-argument', 'Provide a new 20-character request ID.');
  }
  const requestedStart = parseUtcStart(request.data.requestedStart);
  const requestedMode = readSessionMode(request.data.sessionMode);
  let topic = request.data.topic;
  if (topic === undefined) {
    topic = '';
  }
  if (typeof topic !== 'string' || topic.length > 200) {
    throw new HttpsError('invalid-argument', 'Keep the session topic within 200 characters.');
  }
  topic = topic.trim();
  const firestore = getFirestore();
  const sessionId = sessionIdFor(user.uid, requestId);
  const reference = firestore.collection('sessionRequests').doc(sessionId);
  return firestore.runTransaction(async (transaction) => {
    const existingSnapshot = await transaction.get(reference);
    const conversationSnapshot = await transaction.get(firestore.collection('conversations').doc(conversationId));
    const conversation = conversationSnapshot.data();
    if (!conversation || conversation.studentId !== user.uid) {
      throw new HttpsError('permission-denied', 'Only the student in this conversation can request a session.');
    }
    if (existingSnapshot.exists) {
      const existing = existingSnapshot.data();
      if (existing.studentId !== user.uid || existing.conversationId !== conversationId
        || existing.counsellorId !== conversation.counsellorId
        || !(existing.requestedStart instanceof Timestamp)
        || !existing.requestedStart.isEqual(requestedStart) || existing.topic !== topic
        || (existing.requestedMode || 'unspecified') !== requestedMode) {
        throw new HttpsError('invalid-argument', 'This request ID was already used with different session details.');
      }
      return { sessionId };
    }

    const studentSnapshot = await transaction.get(firestore.collection('userProfiles').doc(user.uid));
    const counsellorSnapshot = await transaction.get(
      firestore.collection('userProfiles').doc(conversation.counsellorId),
    );
    const student = studentSnapshot.data();
    const counsellor = counsellorSnapshot.data();
    if (student?.role !== 'student' || student.status !== 'active') {
      throw new HttpsError('permission-denied', 'This account cannot request a session.');
    }
    if (counsellor?.role !== 'counsellor' || counsellor.status !== 'active') {
      throw new HttpsError('failed-precondition', 'This counsellor is not available.');
    }
    await requireActiveCounterpart(conversation.counsellorId);
    validateCampusSlot(requestedStart, counsellor);
    transaction.create(reference, {
      conversationId,
      studentId: user.uid,
      counsellorId: conversation.counsellorId,
      studentAlias: conversation.studentAlias,
      status: 'requested',
      requestedStart,
      scheduledStart: null,
      durationMinutes: sessionDurationMinutes,
      topic,
      requestedMode,
      sessionMode: requestedMode,
      meetingDetails: '',
      createdAt: FieldValue.serverTimestamp(),
      revision: 0,
    });
    createSessionNotification(transaction, conversation.counsellorId, sessionId, conversationId, 0);
    return { sessionId };
  });
}

function lockIdFor(counsellorId, date) {
  return createHash('sha256').update(JSON.stringify([counsellorId, date])).digest('hex');
}

function reservationsWithout(snapshot, sessionId) {
  if (!snapshot.exists) {
    return [];
  }
  const reservations = snapshot.data().reservations;
  if (!Array.isArray(reservations)) {
    throw new HttpsError('failed-precondition', 'Scheduling information needs administrator review.');
  }
  const remaining = [];
  for (const reservation of reservations) {
    if (typeof reservation.sessionId !== 'string' || !(reservation.start instanceof Timestamp)
      || !(reservation.end instanceof Timestamp) || reservation.start.toMillis() >= reservation.end.toMillis()) {
      throw new HttpsError('failed-precondition', 'Scheduling information needs administrator review.');
    }
    if (reservation.sessionId !== sessionId) {
      remaining.push(reservation);
    }
  }
  return remaining;
}

async function respondToSession(request) {
  const user = await requireActiveUser(request);
  checkFields(request.data, ['sessionId', 'status', 'scheduledStart', 'sessionMode', 'meetingDetails']);
  const sessionId = readDocumentId(request.data, 'sessionId');
  const status = request.data.status;
  if (!['scheduled', 'declined', 'cancelled'].includes(status)) {
    throw new HttpsError('invalid-argument', 'Choose scheduled, declined or cancelled.');
  }
  if (status !== 'scheduled' && (request.data.sessionMode !== undefined
    || request.data.meetingDetails !== undefined)) {
    throw new HttpsError('invalid-argument', 'Meeting details can change only when scheduling.');
  }
  if (request.data.sessionMode !== undefined) readSessionMode(request.data.sessionMode);
  if (request.data.meetingDetails !== undefined) readMeetingDetails(request.data.meetingDetails);
  let suppliedStart;
  if (request.data.scheduledStart !== undefined) {
    if (status !== 'scheduled') {
      throw new HttpsError('invalid-argument', 'Supply a start time only when scheduling.');
    }
    suppliedStart = parseUtcStart(request.data.scheduledStart);
  }

  const firestore = getFirestore();
  const reference = firestore.collection('sessionRequests').doc(sessionId);
  return firestore.runTransaction(async (transaction) => {
    const sessionSnapshot = await transaction.get(reference);
    if (!sessionSnapshot.exists) {
      throw new HttpsError('not-found', 'This session request is not available.');
    }
    const session = sessionSnapshot.data();
    const conversationSnapshot = await transaction.get(
      firestore.collection('conversations').doc(session.conversationId),
    );
    const studentSnapshot = await transaction.get(firestore.collection('userProfiles').doc(session.studentId));
    const counsellorSnapshot = await transaction.get(firestore.collection('userProfiles').doc(session.counsellorId));
    const conversation = conversationSnapshot.data();
    const student = studentSnapshot.data();
    const counsellor = counsellorSnapshot.data();
    if (!conversation || conversation.studentId !== session.studentId
      || conversation.counsellorId !== session.counsellorId) {
      throw new HttpsError('failed-precondition', 'The session participants need administrator review.');
    }
    const isStudent = user.uid === session.studentId && student?.role === 'student' && student.status === 'active';
    const isCounsellor = user.uid === session.counsellorId
      && counsellor?.role === 'counsellor' && counsellor.status === 'active';
    if ((!isStudent && !isCounsellor) || (isStudent && status !== 'cancelled')) {
      throw new HttpsError('permission-denied', 'This account cannot change that session.');
    }

    let scheduledStart = suppliedStart;
    const sessionMode = readSessionMode(request.data.sessionMode ?? session.sessionMode);
    const meetingDetails = readMeetingDetails(request.data.meetingDetails ?? session.meetingDetails);
    if (status === 'scheduled' && !scheduledStart) {
      scheduledStart = session.scheduledStart || session.requestedStart;
    }
    if (session.status === status && (status !== 'scheduled'
      || (session.scheduledStart instanceof Timestamp && session.scheduledStart.isEqual(scheduledStart)
        && sessionMode === (session.sessionMode || 'unspecified')
        && meetingDetails === (session.meetingDetails || '')))) {
      return {};
    }
    if (!['requested', 'scheduled'].includes(session.status)
      || (session.status === 'scheduled' && status === 'declined')) {
      throw new HttpsError('failed-precondition', 'This session can no longer make that transition.');
    }

    let slot;
    if (status === 'scheduled') {
      if (student?.role !== 'student' || student.status !== 'active') {
        throw new HttpsError('failed-precondition', 'The student is not available.');
      }
      await requireActiveCounterpart(session.studentId);
      slot = validateCampusSlot(scheduledStart, counsellor);
    }

    let oldLockReference;
    let oldLockSnapshot;
    let oldDate;
    if (session.status === 'scheduled') {
      if (!(session.scheduledStart instanceof Timestamp)) {
        throw new HttpsError('failed-precondition', 'The stored session time needs administrator review.');
      }
      oldDate = campusDateFor(session.scheduledStart);
      oldLockReference = firestore.collection('scheduleLocks').doc(lockIdFor(session.counsellorId, oldDate));
      oldLockSnapshot = await transaction.get(oldLockReference);
    }
    let newLockReference;
    let newLockSnapshot;
    if (slot) {
      newLockReference = firestore.collection('scheduleLocks').doc(lockIdFor(session.counsellorId, slot.date));
      if (oldLockReference?.id === newLockReference.id) {
        newLockSnapshot = oldLockSnapshot;
      } else {
        newLockSnapshot = await transaction.get(newLockReference);
      }
    }

    let newReservations;
    if (slot) {
      newReservations = reservationsWithout(newLockSnapshot, sessionId);
      for (const reservation of newReservations) {
        if (slot.start.toMillis() < reservation.end.toMillis()
          && slot.end.toMillis() > reservation.start.toMillis()) {
          throw new HttpsError('already-exists', 'That time overlaps another scheduled session.');
        }
      }
      newReservations.push({ sessionId, start: slot.start, end: slot.end });
    }
    if (oldLockReference && oldLockReference.id !== newLockReference?.id) {
      transaction.set(oldLockReference, {
        counsellorId: session.counsellorId,
        date: oldDate,
        reservations: reservationsWithout(oldLockSnapshot, sessionId),
      });
    }
    if (slot) {
      transaction.set(newLockReference, {
        counsellorId: session.counsellorId, date: slot.date, reservations: newReservations,
      });
    }
    const revision = (session.revision || 0) + 1;
    const changes = { status, revision, updatedAt: FieldValue.serverTimestamp(), updatedBy: user.uid };
    if (slot) {
      changes.scheduledStart = slot.start;
      changes.sessionMode = sessionMode;
      changes.meetingDetails = meetingDetails;
    }
    transaction.update(reference, changes);
    let recipientId = session.studentId;
    if (isStudent) {
      recipientId = session.counsellorId;
    }
    createSessionNotification(transaction, recipientId, sessionId, session.conversationId, revision);
    return {};
  });
}

module.exports = {
  readSessionMode,
  readMeetingDetails,
  sessionIdFor,
  parseUtcStart,
  campusDateFor,
  validateCampusSlot,
  lockIdFor,
  requestSession,
  respondToSession,
};
