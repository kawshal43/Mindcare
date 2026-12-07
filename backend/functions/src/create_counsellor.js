const { createHash } = require('node:crypto');
const { Timestamp } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');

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

  if (fullName.length === 0 || fullName.length > 100) {
    throw new HttpsError('invalid-argument', 'Enter a full name of 1 to 100 characters.');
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
    // A stable UID lets retries finish a failed directory write without creating another login.
    const uid = 'counsellor-' + createHash('sha256').update(email).digest('hex');
    const directory = firestore.collection('accountDirectory').doc(uid);
    const existing = await directory.get();
    if (existing.exists) {
      confirmDirectoryRecord(existing.data(), email);
      const user = await auth.getUser(uid);
      if (user.email !== email) {
        throw new HttpsError('failed-precondition', 'This account needs review.');
      }
      return { uid, created: false };
    }

    const user = await createOrRecoverUser(auth, uid, account);
    const created = await firestore.runTransaction(async (transaction) => {
      const current = await transaction.get(directory);
      if (current.exists) {
        confirmDirectoryRecord(current.data(), email);
        return false;
      }
      transaction.create(directory, {
        fullName,
        email,
        role: 'counsellor',
        status: user.disabled ? 'disabled' : 'active',
        createdAt: Timestamp.fromDate(new Date(user.metadata.creationTime)),
      });
      return true;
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
