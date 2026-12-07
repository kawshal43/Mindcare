const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { requireCurrentSession } = require('./auth_session');

async function requireActiveUser(request, requiredRole) {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError('unauthenticated', 'Sign in to use support services.');
  }

  let account;
  try {
    account = await getAuth().getUser(uid);
  } catch (error) {
    if (error.code === 'auth/user-not-found') {
      throw new HttpsError('unauthenticated', 'Sign in again to verify this account.');
    }
    throw new HttpsError('unavailable', 'Could not verify this account. Please retry.');
  }
  if (account.disabled || account.customClaims?.admin === true
    || request.auth.token?.admin === true) {
    throw new HttpsError('permission-denied', 'This account cannot use support services.');
  }
  requireCurrentSession(request, account);

  const snapshot = await getFirestore().collection('userProfiles').doc(uid).get();
  const profile = snapshot.data();
  if (!profile || profile.status !== 'active'
    || !['student', 'counsellor'].includes(profile.role)
    || (requiredRole && profile.role !== requiredRole)) {
    throw new HttpsError('permission-denied', 'This account cannot perform that action.');
  }
  requireCurrentSession(request, account, profile);
  return { uid, profile };
}

function readDocumentId(data, fieldName) {
  const value = data?.[fieldName];
  if (typeof value !== 'string' || value.length === 0 || value.length > 128
    || value.includes('/') || value === '.' || value === '..') {
    throw new HttpsError('invalid-argument', `Provide a valid ${fieldName}.`);
  }
  return value;
}

module.exports = { requireActiveUser, readDocumentId };
