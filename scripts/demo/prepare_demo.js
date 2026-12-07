const path = require('node:path');
const { createRequire } = require('node:module');
const { spawnSync } = require('node:child_process');
const { setTimeout: wait } = require('node:timers/promises');

async function main() {
  const demoRoot = path.resolve(process.argv[2]);
  const projectId = process.env.GCLOUD_PROJECT || '';
  if (!projectId.startsWith('demo-')
    || !/^127\.0\.0\.1:\d+$/.test(process.env.FIREBASE_AUTH_EMULATOR_HOST || '')
    || !/^127\.0\.0\.1:\d+$/.test(process.env.FIRESTORE_EMULATOR_HOST || '')) {
    throw new Error('Demo preparation requires the local synthetic emulators.');
  }
  const functionsHost = process.env.FUNCTIONS_EMULATOR_HOST || '127.0.0.1:5001';
  if (!/^127\.0\.0\.1:\d+$/.test(functionsHost)) {
    throw new Error('Demo preparation requires local Functions.');
  }
  for (const name of ['completeStudentProfile', 'openConversation', 'saveDailyMood', 'reviewAlert']) {
    let ready = false;
    const deadline = Date.now() + 360000;
    while (Date.now() < deadline) {
      try {
        const response = await fetch(`http://${functionsHost}/${projectId}/us-central1/${name}`, {
          method: 'POST', headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ data: {} }), signal: AbortSignal.timeout(305000),
        });
        if (response.status === 401) { ready = true; break; }
      } catch (_) {
        // Wait for one cold worker before retrying; short probes can start duplicate workers.
      }
      await wait(1000);
    }
    if (!ready) throw new Error('A required local callable did not become ready.');
    console.log(`Backend ready: ${name}`);
  }
  const requireBackend = createRequire(path.join(demoRoot, 'backend/functions/package.json'));
  const { initializeApp, deleteApp } = requireBackend('firebase-admin/app');
  const { getAuth } = requireBackend('firebase-admin/auth');
  const { getFirestore } = requireBackend('firebase-admin/firestore');
  const app = initializeApp({ projectId });
  let needsSeed = false;
  try {
    for (const uid of ['student-demo', 'counsellor-demo', 'admin-demo']) {
      await getAuth(app).getUser(uid);
    }
    for (const uid of ['student-demo', 'counsellor-demo']) {
      const profile = await getFirestore(app).collection('userProfiles').doc(uid).get();
      if (!profile.exists) needsSeed = true;
    }
  } catch (error) {
    if (error.code !== 'auth/user-not-found') throw error;
    needsSeed = true;
  } finally {
    await deleteApp(app);
  }
  if (needsSeed) {
    const result = spawnSync(process.execPath, ['scripts/seed_emulator.js'], {
      cwd: path.join(demoRoot, 'backend/functions'), env: process.env, stdio: 'inherit',
    });
    if (result.status !== 0) throw new Error('Synthetic demo setup did not finish.');
  }
  console.log('Demo ready. Open the app addresses printed by the launcher in separate tabs.');
}

main().catch(() => {
  console.error('Demo preparation failed. Check the emulator log and local prerequisites.');
  process.exitCode = 1;
});
