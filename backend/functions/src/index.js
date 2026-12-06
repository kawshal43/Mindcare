const { getApps, initializeApp } = require('firebase-admin/app');
const { onCall } = require('firebase-functions/v2/https');
const { completeStudentProfile } = require('./complete_student_profile');

if (getApps().length === 0) {
  initializeApp();
}

exports.completeStudentProfile = onCall(
  { region: 'us-central1' },
  completeStudentProfile,
);
