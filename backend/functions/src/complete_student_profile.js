const { getApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { requireCurrentSession } = require('./auth_session');

function checkStudentEmail(email, emailVerified, isDemoEnvironment, settings) {
  if (typeof email !== 'string') {
    throw new HttpsError('failed-precondition', 'An email address is required.');
  }
  const separator = email.lastIndexOf('@');
  const domain = email.slice(separator + 1).toLowerCase();
  if (separator < 1 || domain.length === 0) {
    throw new HttpsError('failed-precondition', 'An email address is required.');
  }

  if (isDemoEnvironment) {
    if (!domain.endsWith('.test')) {
      throw new HttpsError(
        'permission-denied',
        'Use a synthetic .test email address in the demo environment.',
      );
    }
    return;
  }

  if (emailVerified !== true) {
    throw new HttpsError('failed-precondition', 'Verify your email first.');
  }
  const allowedDomains = settings?.allowedEmailDomains;
  if (!Array.isArray(allowedDomains) || allowedDomains.length === 0) {
    throw new HttpsError(
      'failed-precondition',
      'Student registration has not been configured by the administrator.',
    );
  }

  for (const allowedDomain of allowedDomains) {
    if (typeof allowedDomain !== 'string' || allowedDomain.trim().length === 0) {
      throw new HttpsError('failed-precondition', 'Registration settings are invalid.');
    }
  }
  for (const allowedDomain of allowedDomains) {
    if (domain === allowedDomain.trim().toLowerCase()) {
      return;
    }
  }
  throw new HttpsError('permission-denied', 'This email domain is not eligible.');
}

async function completeStudentProfile(request) {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError('unauthenticated', 'Sign in before completing registration.');
  }
  if (request.auth.token?.admin === true) {
    throw new HttpsError('permission-denied', 'This account cannot register as a student.');
  }

  const data = request.data;
  if (!data || typeof data !== 'object' || Array.isArray(data)) {
    throw new HttpsError('invalid-argument', 'Provide a display name.');
  }
  for (const key of Object.keys(data)) {
    if (key !== 'displayName') {
      throw new HttpsError('invalid-argument', 'Only a display name may be supplied.');
    }
  }
  if (typeof data.displayName !== 'string') {
    throw new HttpsError('invalid-argument', 'Provide a display name.');
  }
  const displayName = data.displayName.trim();
  if (displayName.length === 0 || displayName.length > 80) {
    throw new HttpsError('invalid-argument', 'Enter a name between 1 and 80 characters.');
  }

  let account;
  try {
    account = await getAuth().getUser(uid);
  } catch (error) {
    if (error.code === 'auth/user-not-found') {
      throw new HttpsError('unauthenticated', 'Sign in again to complete registration.');
    }
    throw new HttpsError('internal', 'Could not verify the account. Please retry.');
  }
  if (account.disabled || account.customClaims?.admin === true) {
    throw new HttpsError('permission-denied', 'This account cannot register as a student.');
  }
  if (account.customClaims?.role && account.customClaims.role !== 'student') {
    throw new HttpsError('permission-denied', 'This account cannot register as a student.');
  }
  const validAfterSeconds = requireCurrentSession(request, account);

  const firestore = getFirestore();
  const profileReference = firestore.collection('userProfiles').doc(uid);
  const directoryReference = firestore.collection('accountDirectory').doc(uid);
  const projectId = getApp().options.projectId || process.env.GCLOUD_PROJECT || '';
  const isDemoEnvironment = projectId.startsWith('demo-')
    && Boolean(process.env.FIREBASE_AUTH_EMULATOR_HOST)
    && Boolean(process.env.FIRESTORE_EMULATOR_HOST);

  return firestore.runTransaction(async (transaction) => {
    const profileSnapshot = await transaction.get(profileReference);
    const directorySnapshot = await transaction.get(directoryReference);
    const profile = profileSnapshot.data();
    const directoryAccount = directorySnapshot.data();

    if (profileSnapshot.exists && (profile.role !== 'student' || profile.status !== 'active')) {
      throw new HttpsError('permission-denied', 'This account cannot register as a student.');
    }
    if (directorySnapshot.exists
      && (directoryAccount.role !== 'student' || directoryAccount.status !== 'active')) {
      throw new HttpsError('permission-denied', 'This account cannot register as a student.');
    }
    requireCurrentSession(request, account, profile);

    let registrationSettings;
    if (!isDemoEnvironment) {
      const settingsSnapshot = await transaction.get(
        firestore.collection('registrationSettings').doc('current'),
      );
      registrationSettings = settingsSnapshot.data();
    }
    checkStudentEmail(
      account.email,
      account.emailVerified,
      isDemoEnvironment,
      registrationSettings,
    );

    if (!profileSnapshot.exists) {
      transaction.create(profileReference, {
        displayName,
        role: 'student',
        status: 'active',
        authValidAfterSeconds: validAfterSeconds,
        anonymousChat: true,
        notificationsEnabled: false,
        isOnDuty: false,
        workingStartMinutes: 540,
        workingEndMinutes: 1020,
      });
    }
    if (!directorySnapshot.exists) {
      let directoryName = displayName;
      if (profileSnapshot.exists) {
        directoryName = profile.displayName;
        if (typeof directoryName !== 'string' || directoryName.trim().length === 0) {
          throw new HttpsError('failed-precondition', 'Ask the administrator to repair this profile.');
        }
      }
      transaction.create(directoryReference, {
        fullName: directoryName,
        email: account.email,
        role: 'student',
        status: 'active',
        createdAt: FieldValue.serverTimestamp(),
      });
    }

    return { uid, profileCreated: !profileSnapshot.exists };
  });
}

module.exports = { completeStudentProfile, checkStudentEmail };
