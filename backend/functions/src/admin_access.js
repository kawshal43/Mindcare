const { getAuth } = require('firebase-admin/auth');
const { HttpsError } = require('firebase-functions/v2/https');

function isActiveAdmin(account) {
  return Boolean(account && !account.disabled && account.customClaims?.admin === true);
}

async function activeAdminAccount(uid, auth = getAuth()) {
  try {
    const account = await auth.getUser(uid);
    return isActiveAdmin(account) ? account : null;
  } catch (error) {
    if (error.code === 'auth/user-not-found') return null;
    throw error;
  }
}

async function requireActiveAdmin(request) {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in to continue.');
  if (request.auth.token?.admin !== true) {
    throw new HttpsError('permission-denied', 'Administrator access required.');
  }
  let account;
  try {
    account = await activeAdminAccount(uid);
  } catch (_) {
    throw new HttpsError('unavailable', 'Could not verify this administrator. Please retry.');
  }
  if (!account) throw new HttpsError('permission-denied', 'Administrator access required.');
  const authenticatedAt = request.auth.token.auth_time;
  if (!Number.isFinite(authenticatedAt)
    || Math.floor(Date.parse(account.tokensValidAfterTime) / 1000) > authenticatedAt) {
    throw new HttpsError('unauthenticated', 'Sign in again to continue.');
  }
  return { uid };
}

module.exports = { isActiveAdmin, activeAdminAccount, requireActiveAdmin };
