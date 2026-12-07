const { createHash } = require('node:crypto');
const { FieldValue, Timestamp } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { authValidAfterSeconds } = require('./auth_session');

async function requireAdmin(request, auth) {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to continue.');
  }
  if (request.auth.token.admin !== true) {
    throw new HttpsError('permission-denied', 'Administrator access required.');
  }

  let admin;
  try {
    admin = await auth.getUser(request.auth.uid);
  } catch (error) {
    if (error.code !== 'auth/user-not-found') {
      throw error;
    }
  }
  if (!admin || admin.disabled || admin.customClaims?.admin !== true) {
    throw new HttpsError('permission-denied', 'Administrator access required.');
  }
  if (Date.parse(admin.tokensValidAfterTime) > request.auth.token.auth_time * 1000) {
    throw new HttpsError('unauthenticated', 'Sign in again to continue.');
  }
}

function readAccountDetails(data) {
  const fullName = typeof data?.fullName === 'string' ? data.fullName.trim() : '';
  const email = typeof data?.email === 'string' ? data.email.trim().toLowerCase() : '';
  const password = data?.password;

  if (fullName.length === 0 || fullName.length > 80) {
    throw new HttpsError('invalid-argument', 'Enter a full name of 1 to 80 characters.');
  }
  if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new HttpsError('invalid-argument', 'Enter a valid email address.');
  }
  if (typeof password !== 'string' || password.length < 8 || password.length > 4096) {
    throw new HttpsError('invalid-argument', 'Enter a password of 8 to 4096 characters.');
  }
  return { fullName, email, password };
}

function confirmDirectoryRecord(record, email) {
  if (record.email !== email || record.role !== 'counsellor') {
    throw new HttpsError('failed-precondition', 'This account directory entry needs review.');
  }
}

async function createOrRecoverUser(auth, uid, { fullName, email, password }) {
  try {
    return await auth.createUser({ uid, email, password, displayName: fullName });
  } catch (error) {
    if (error.code === 'auth/invalid-password' || error.code === 'auth/invalid-email') {
      throw new HttpsError('invalid-argument', 'Check the email and password requirements.');
    }
    if (error.code !== 'auth/email-already-exists' && error.code !== 'auth/uid-already-exists') {
      throw error;
    }
    const user = await auth.getUserByEmail(email);
    if (user.uid !== uid || user.displayName !== fullName) {
      throw new HttpsError('already-exists', 'An account already uses this email address.');
    }
    return user;
  }
}

async function createCounsellorAccount(request, auth, firestore) {
  try {
    await requireAdmin(request, auth);
    const account = readAccountDetails(request.data);
    const { fullName, email } = account;
    // A stable UID lets retries finish an incomplete provisioning attempt without creating another login.
    const uid = 'counsellor-' + createHash('sha256').update(email).digest('hex');
    const directory = firestore.collection('accountDirectory').doc(uid);
    const profile = firestore.collection('userProfiles').doc(uid);
    const statusLock = firestore.collection('accountStatusLocks').doc(uid);
    const existing = await directory.get();

    let user;
    if (existing.exists) {
      confirmDirectoryRecord(existing.data(), email);
      user = await auth.getUser(uid);
    } else {
      user = await createOrRecoverUser(auth, uid, account);
    }
    if (user.email !== email || user.customClaims?.admin === true ||
        (user.customClaims?.role && user.customClaims.role !== 'counsellor')) {
      throw new HttpsError('failed-precondition', 'This account needs review.');
    }

    const status = user.disabled ? 'disabled' : 'active';
    const created = await firestore.runTransaction(async (transaction) => {
      const current = await transaction.get(directory);
      const currentProfile = await transaction.get(profile);
      const lock = await transaction.get(statusLock);
      if (lock.data()?.expiresAt?.toMillis() > Date.now()) {
        throw new HttpsError('aborted', 'An account change is in progress. Please retry.');
      }
      if (current.exists) {
        confirmDirectoryRecord(current.data(), email);
      }
      if ((current.exists && current.data().status !== status) ||
          (currentProfile.exists && (currentProfile.data().role !== 'counsellor' ||
            currentProfile.data().status !== status))) {
        throw new HttpsError('failed-precondition', 'This account needs review.');
      }

      if (!currentProfile.exists) {
        transaction.create(profile, {
          displayName: current.exists ? current.data().fullName : fullName,
          role: 'counsellor',
          status,
          authValidAfterSeconds: authValidAfterSeconds(user),
          anonymousChat: true,
          notificationsEnabled: false,
          isOnDuty: false,
          workingStartMinutes: 540,
          workingEndMinutes: 1020,
        });
      }
      if (!current.exists) {
        transaction.create(directory, {
          fullName: currentProfile.exists ? currentProfile.data().displayName : fullName,
          email,
          role: 'counsellor',
          status,
          createdAt: Timestamp.fromDate(new Date(user.metadata.creationTime)),
        });
      }
      if (!current.exists || !currentProfile.exists) {
        transaction.create(firestore.collection('accountActivity').doc(), {
          action: 'counsellorCreated',
          actorUid: request.auth.uid,
          accountUid: uid,
          createdAt: FieldValue.serverTimestamp(),
        });
      }
      return !current.exists || !currentProfile.exists;
    });
    return { uid, created };
  } catch (error) {
    if (error instanceof HttpsError) {
      throw error;
    }
    if (error.code === 'auth/user-not-found') {
      throw new HttpsError('failed-precondition', 'This account needs review.');
    }
    throw new HttpsError('internal', 'Counsellor setup could not finish. Retry with the same details.');
  }
}

module.exports = { createCounsellorAccount };
