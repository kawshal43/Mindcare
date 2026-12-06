const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { onCall } = require('firebase-functions/v2/https');
const { createCounsellorAccount } = require('./create_counsellor');

initializeApp();

exports.createCounsellor = onCall({ region: 'asia-south1' }, (request) =>
  createCounsellorAccount(request, getAuth(), getFirestore()),
);
