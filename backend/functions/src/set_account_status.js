const { randomUUID } = require('node:crypto');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue, Timestamp } = require('firebase-admin/firestore');
const { HttpsError, onCall } = require('firebase-functions/v2/https');
const { authValidAfterSeconds, profileAuthValidAfterSeconds } = require('./auth_session');

const lockDurationMs = 120000;
const supportedRoles = ['student', 'counsellor'];

async function requireAdmin(caller, auth) {
  if (!caller) {
    throw new HttpsError('unauthenticated', 'Sign in to continue.');
  }
  if (caller.token.admin !== true) {
    throw new HttpsError('permission-denied', 'Administrator access required.');
  }

  const admin = await auth.getUser(caller.uid);
  if (admin.disabled || admin.customClaims?.admin !== true) {
    throw new HttpsError('permission-denied', 'Administrator access required.');
  }
  if (Date.parse(admin.tokensValidAfterTime) > caller.token.auth_time * 1000) {
    throw new HttpsError('unauthenticated', 'Sign in again to continue.');
  }
}

function verifyDirectoryAccount(record, user) {
  if (!record || !supportedRoles.includes(record.role) || record.email !== user.email) {
    throw new HttpsError('failed-precondition', 'This account directory entry needs review.');
  }
}

function verifyProfile(profile, role) {
  if (profile && profile.role !== role) {
    throw new HttpsError('failed-precondition', 'The account and profile roles do not match.');
  }
}

async function setAccountStatus(request, auth, firestore) {
  let lock;
  let lockId;
  try {
    await requireAdmin(request.auth, auth);
    const { uid, status } = request.data ?? {};
    if (typeof uid !== 'string' || uid.length > 128 ||
        !uid.trim() || uid.includes('/') || uid === '.' || uid === '..' ||
        (status !== 'active' && status !== 'disabled')) {
      throw new HttpsError('invalid-argument', 'Provide an account UID and an active or disabled status.');
    }
    if (uid === request.auth.uid) {
      throw new HttpsError('permission-denied', 'Your own account cannot be changed here.');
    }

    const account = firestore.collection('accountDirectory').doc(uid);
    const profile = firestore.collection('userProfiles').doc(uid);
    lock = firestore.collection('accountStatusLocks').doc(uid);
    const operationId = randomUUID();

    await firestore.runTransaction(async (transaction) => {
      const current = await transaction.get(account);
      const previousLock = await transaction.get(lock);
      if (!current.exists) {
        throw new HttpsError('not-found', 'Account directory entry not found.');
      }
      const now = Date.now();
      if (previousLock.data()?.expiresAt?.toMillis() > now) {
        throw new HttpsError('aborted', 'An account change is in progress. Please retry.');
      }
      transaction.set(lock, {
        operationId,
        expiresAt: Timestamp.fromMillis(now + lockDurationMs),
      });
    });
    lockId = operationId;

    const user = await auth.getUser(uid);
    if (user.customClaims?.admin === true) {
      throw new HttpsError('permission-denied', 'Administrator accounts are managed separately.');
    }
    const record = (await account.get()).data();
    verifyDirectoryAccount(record, user);
    verifyProfile((await profile.get()).data(), record.role);

    const syncStatus = (validAfterSeconds) => firestore.runTransaction(async (transaction) => {
      const currentLock = await transaction.get(lock);
      const directory = await transaction.get(account);
      const currentProfile = await transaction.get(profile);
      if (currentLock.data()?.operationId !== lockId) {
        throw new HttpsError('aborted', 'The account change expired. Please retry.');
      }
      verifyDirectoryAccount(directory.data(), user);
      verifyProfile(currentProfile.data(), directory.data().role);
      if (directory.data().status !== status) {
        transaction.create(firestore.collection('accountActivity').doc(), {
          action: status === 'disabled' ? 'accountDisabled' : 'accountEnabled',
          actorUid: request.auth.uid,
          accountUid: uid,
          createdAt: FieldValue.serverTimestamp(),
        });
      }
      transaction.update(account, { status });
      if (currentProfile.exists) {
        const changes = { status };
        if (status === 'active') {
          changes.authValidAfterSeconds = Math.max(
            profileAuthValidAfterSeconds(currentProfile.data()), validAfterSeconds,
          );
        }
        transaction.update(profile, changes);
      }
    });

    if (status === 'disabled') {
      // Close Firestore access before changing Auth, so a partial failure stays restricted.
      await syncStatus();
      if (!user.disabled) {
        await auth.updateUser(uid, { disabled: true });
      }
      await auth.revokeRefreshTokens(uid);
    } else {
      if (user.disabled) {
        await auth.revokeRefreshTokens(uid);
        await auth.updateUser(uid, { disabled: false });
      }
      const currentUser = await auth.getUser(uid);
      await syncStatus(authValidAfterSeconds(currentUser));
    }
    return { uid, status };
  } catch (error) {
    if (error instanceof HttpsError) {
      throw error;
    }
    if (error.code === 'auth/user-not-found') {
      throw new HttpsError('not-found', 'The Firebase Authentication account was not found.');
    }
    throw new HttpsError('internal', 'The account status change could not finish. Retry the same status.');
  } finally {
    if (lockId) {
      try {
        await firestore.runTransaction(async (transaction) => {
          if ((await transaction.get(lock)).data()?.operationId === lockId) {
            transaction.delete(lock);
          }
        });
      } catch (_) {
        // A failed cleanup can be retried when this lock expires.
      }
    }
  }
}

const setAccountStatusCallable = onCall(
  { region: 'asia-south1', timeoutSeconds: 30 },
  (request) => setAccountStatus(request, getAuth(), getFirestore()),
);

module.exports = { setAccountStatus, setAccountStatusCallable };
