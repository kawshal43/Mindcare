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
  let ready = false;
  for (let attempt = 0; attempt < 180; attempt += 1) {
    try {
      const response = await fetch(`http://${functionsHost}/${projectId}/us-central1/completeStudentProfile`, {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ data: {} }), signal: AbortSignal.timeout(3000),
      });
      if (response.status === 401) { ready = true; break; }
    } catch (_) {
      // Auth and Firestore can start before the callable exports are ready.
    }
    await wait(1000);
  }
  if (!ready) throw new Error('The local Firebase functions did not become ready.');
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
  console.log('Demo ready. Open http://127.0.0.1:8301, :8302 and :8303 in separate tabs.');
}

main().catch(() => {
  console.error('Demo preparation failed. Check the emulator log and local prerequisites.');
  process.exitCode = 1;
});
