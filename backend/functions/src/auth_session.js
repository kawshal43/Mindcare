const { HttpsError } = require('firebase-functions/v2/https');

function authValidAfterSeconds(account) {
  const validAfter = Date.parse(account?.tokensValidAfterTime);
  if (!Number.isFinite(validAfter) || validAfter < 0) {
    throw new HttpsError('unavailable', 'Could not verify this session. Please retry.');
  }
  return Math.floor(validAfter / 1000);
}

function profileAuthValidAfterSeconds(profile) {
  const value = profile?.authValidAfterSeconds;
  if (value === undefined) return 0;
  if (!Number.isSafeInteger(value) || value < 0) {
    throw new HttpsError('failed-precondition', 'This account needs administrator review.');
  }
  return value;
}

function requireCurrentSession(request, account, profile) {
  const authenticatedAt = request.auth?.token?.auth_time;
  if (!Number.isSafeInteger(authenticatedAt) || authenticatedAt < 0) {
    throw new HttpsError('unauthenticated', 'Sign in again to continue.');
  }
  const validAfter = Math.max(authValidAfterSeconds(account), profileAuthValidAfterSeconds(profile));
  if (authenticatedAt < validAfter) {
    throw new HttpsError('unauthenticated', 'Sign in again to continue.');
  }
  return validAfter;
}

module.exports = { authValidAfterSeconds, profileAuthValidAfterSeconds, requireCurrentSession };
