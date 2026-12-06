const assert = require('node:assert/strict');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const test = require('node:test');

function runSeed(overrides) {
  return spawnSync(process.execPath, ['scripts/seed_emulator.js'], {
    cwd: path.join(__dirname, '..'),
    env: {
      ...process.env,
      GCLOUD_PROJECT: 'demo-mindcare',
      FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099',
      FIRESTORE_EMULATOR_HOST: '127.0.0.1:8080',
      ...overrides,
    },
    encoding: 'utf8',
    timeout: 15000,
  });
}

test('seed refuses a project outside the demo namespace', () => {
  const result = runSeed({ GCLOUD_PROJECT: 'mindcare-live' });

  assert.equal(result.status, 1);
  assert.match(result.stderr, /requires a demo- project ID/);
});

test('seed requires both local emulator addresses', () => {
  const missingAuth = runSeed({ FIREBASE_AUTH_EMULATOR_HOST: '' });
  const missingFirestore = runSeed({ FIRESTORE_EMULATOR_HOST: '' });

  assert.equal(missingAuth.status, 1);
  assert.match(missingAuth.stderr, /FIREBASE_AUTH_EMULATOR_HOST must point/);
  assert.equal(missingFirestore.status, 1);
  assert.match(missingFirestore.stderr, /FIRESTORE_EMULATOR_HOST must point/);
});

test('seed refuses emulator addresses outside the local machine', () => {
  const result = runSeed({ FIRESTORE_EMULATOR_HOST: 'example.com:8080' });

  assert.equal(result.status, 1);
  assert.match(result.stderr, /FIRESTORE_EMULATOR_HOST must point/);
});
