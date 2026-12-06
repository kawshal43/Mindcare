const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

async function seedEmulator() {
  const projectId = process.env.GCLOUD_PROJECT || 'demo-mindcare';
  if (!projectId.startsWith('demo-')) {
    throw new Error('Synthetic seed data requires a demo- project ID.');
  }

  const emulatorVariables = [
    'FIREBASE_AUTH_EMULATOR_HOST',
    'FIRESTORE_EMULATOR_HOST',
  ];
  for (const variableName of emulatorVariables) {
    const emulatorHost = process.env[variableName] || '';
    if (!/^(127\.0\.0\.1|localhost):\d+$/.test(emulatorHost)) {
      throw new Error(`${variableName} must point to a local emulator.`);
    }
  }

  const app = initializeApp({ projectId });
  try {
    const auth = getAuth(app);
    const firestore = getFirestore(app);
    const accounts = [
      {
        uid: 'student-demo',
        email: 'student@mindcare.test',
        displayName: 'Sample Student',
        role: 'student',
      },
      {
        uid: 'counsellor-demo',
        email: 'counsellor@mindcare.test',
        displayName: 'Sample Counsellor',
        role: 'counsellor',
      },
      {
        uid: 'other-student-demo',
        email: 'other.student@mindcare.test',
        displayName: 'Other Sample Student',
        role: 'student',
      },
      {
        uid: 'disabled-student-demo',
        email: 'disabled.student@mindcare.test',
        displayName: 'Disabled Sample Student',
        role: 'student',
        disabled: true,
      },
      {
        uid: 'other-counsellor-demo',
        email: 'other.counsellor@mindcare.test',
        displayName: 'Other Sample Counsellor',
        role: 'counsellor',
      },
      {
        uid: 'admin-demo',
        email: 'admin@mindcare.test',
        displayName: 'Sample Administrator',
        isAdmin: true,
      },
    ];

    const batch = firestore.batch();
    batch.set(firestore.collection('riskSettings').doc('prototype'), {
      enabled: true,
      keywords: ['demo review'],
      detectorVersion: 'keywords-demo-v1',
    });
    for (const account of accounts) {
      const authValues = {
        email: account.email,
        displayName: account.displayName,
        password: 'MindCareDemo123!',
        disabled: account.disabled === true,
        emailVerified: true,
      };
      try {
        await auth.updateUser(account.uid, authValues);
      } catch (error) {
        if (error.code !== 'auth/user-not-found') {
          throw error;
        }
        await auth.createUser({ uid: account.uid, ...authValues });
      }

      if (account.isAdmin) {
        await auth.setCustomUserClaims(account.uid, { admin: true });
        continue;
      }
      await auth.setCustomUserClaims(account.uid, {});

      let status = 'active';
      if (account.disabled) {
        status = 'disabled';
      }
      const isOnDuty = account.role === 'counsellor';
      const profile = {
        displayName: account.displayName,
        role: account.role,
        status,
        anonymousChat: true,
        notificationsEnabled: false,
        isOnDuty,
        workingStartMinutes: 540,
        workingEndMinutes: 1020,
      };
      batch.set(firestore.collection('userProfiles').doc(account.uid), profile);
      batch.set(firestore.collection('accountDirectory').doc(account.uid), {
        fullName: account.displayName,
        email: account.email,
        role: account.role,
        status,
        createdAt: FieldValue.serverTimestamp(),
      });

      if (account.role === 'counsellor') {
        batch.set(firestore.collection('counsellorDirectory').doc(account.uid), {
          displayName: account.displayName,
          isOnDuty,
          status,
          workingStartMinutes: 540,
          workingEndMinutes: 1020,
        });
      }
    }

    await batch.commit();
    console.log(`Seeded ${accounts.length} synthetic accounts in ${projectId}.`);
  } finally {
    await deleteApp(app);
  }
}

seedEmulator().catch((error) => {
  console.error('Emulator seed failed:', error.message);
  process.exitCode = 1;
});
