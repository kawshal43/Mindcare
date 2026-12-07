const assert = require('node:assert/strict');
const test = require('node:test');
const { readGeminiSettings, processGeminiMessage } = require('../src/gemini_message_review');

const environment = {
  GEMINI_ENABLED: 'true', GCLOUD_PROJECT: 'demo-mindcare-ai', FUNCTIONS_EMULATOR: 'true',
  FIRESTORE_EMULATOR_HOST: '127.0.0.1:8180', FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9199',
  GEMINI_SYNTHETIC_STUDENT_IDS: 'student-demo', GEMINI_MODEL: 'gemini-test-model',
};

test('Gemini is off by default and requires an explicit synthetic account allowlist', async () => {
  assert.equal(readGeminiSettings({}).enabled, false);
  assert.deepEqual(await processGeminiMessage('conversation', 'message', { environment: {} }), { status: 'disabled' });
  assert.deepEqual(readGeminiSettings({ ...environment, GEMINI_SYNTHETIC_STUDENT_IDS: '' }).syntheticStudentIds, []);
  const settings = readGeminiSettings(environment);
  assert.equal(settings.syntheticEnvironment, true);
  assert.equal(settings.maxRequestsPerDay, 50);
  assert.deepEqual(settings.syntheticStudentIds, ['student-demo']);
});

test('enabled configuration cannot call Gemini outside the local synthetic environment', async () => {
  for (const change of [
    { GCLOUD_PROJECT: 'mindcare-live' }, { FUNCTIONS_EMULATOR: 'false' },
    { FIRESTORE_EMULATOR_HOST: '' }, { FIRESTORE_EMULATOR_HOST: 'external.example:8180' },
    { FIREBASE_AUTH_EMULATOR_HOST: '' }, { FIREBASE_AUTH_EMULATOR_HOST: 'external.example:9199' },
  ]) {
    const result = await processGeminiMessage('conversation', 'message', {
      environment: { ...environment, ...change },
      analyze: () => assert.fail('External analysis must not run.'),
    });
    assert.equal(result.status, 'synthetic_only');
  }
  assert.equal((await processGeminiMessage('conversation', 'message', {
    environment, firestore: { projectId: 'mindcare-live' },
  })).status, 'synthetic_only');
});

test('daily request limits reject invalid or excessive values', () => {
  for (const limit of ['0', '-1', '1.5', 'unlimited', '1001']) {
    assert.equal(readGeminiSettings({ ...environment, GEMINI_MAX_REQUESTS_PER_DAY: limit }).validLimit, false);
  }
});
