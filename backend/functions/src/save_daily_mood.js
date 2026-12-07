const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { requireActiveUser } = require('./access');

function campusMoodDay(now) {
  return new Date(now.getTime() + 330 * 60 * 1000).toISOString().slice(0, 10);
}

async function saveDailyMood(request) {
  const { uid } = await requireActiveUser(request, 'student');
  const { score, reflection = '' } = request.data ?? {};
  if (!Number.isInteger(score) || score < 1 || score > 5 ||
      typeof reflection !== 'string' || reflection.length > 2000) {
    throw new HttpsError('invalid-argument', 'Choose a mood from 1 to 5 and use up to 2000 characters.');
  }
  const day = campusMoodDay(new Date());
  const firestore = getFirestore();
  const profile = firestore.collection('userProfiles').doc(uid);
  await firestore.runTransaction(async (transaction) => {
    const current = (await transaction.get(profile)).data();
    if (current?.role !== 'student' || current.status !== 'active') {
      throw new HttpsError('permission-denied', 'An active student account is required.');
    }
    transaction.set(profile.collection('dailyMoods').doc(day), {
      score,
      reflection: reflection.trim(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
  return { day };
}

module.exports = { campusMoodDay, saveDailyMood };
