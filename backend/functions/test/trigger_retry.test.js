const assert = require('node:assert/strict');
const { after, test } = require('node:test');
const { deleteApp, getApps } = require('firebase-admin/app');

process.env.GCLOUD_PROJECT = 'demo-mindcare';
process.env.FIREBASE_CONFIG = JSON.stringify({ projectId: 'demo-mindcare' });
const originalGeminiEnabled = process.env.GEMINI_ENABLED;
process.env.GEMINI_ENABLED = 'true';
const handlers = require('../src/index');
if (originalGeminiEnabled === undefined) delete process.env.GEMINI_ENABLED;
else process.env.GEMINI_ENABLED = originalGeminiEnabled;

after(async () => {
  for (const app of getApps()) {
    await deleteApp(app);
  }
});

for (const name of ['onMessageCreated', 'onGeminiMessageCreated', 'syncCounsellorDirectory', 'onNotificationCreated',
  'onAdminNotificationCreated', 'onAdminAccountActivityCreated', 'onAdminResourceWritten']) {
  test(`${name} declares failed-event retries in actual Firebase deployment metadata`, () => {
    const endpoint = handlers[name].__endpoint;
    assert.ok(endpoint.eventTrigger);
    assert.equal(endpoint.eventTrigger.retry, true);
    assert.equal(endpoint.eventTrigger.eventFilters.database, '(default)');
  });
}

test('Gemini trigger binds its secret and bounds parallel execution', () => {
  const endpoint = handlers.onGeminiMessageCreated.__endpoint;
  assert.deepEqual(endpoint.secretEnvironmentVariables, [{ key: 'GEMINI_API_KEY' }]);
  assert.equal(endpoint.timeoutSeconds, 120);
  assert.equal(endpoint.maxInstances, 3);
  assert.equal(endpoint.concurrency, 1);
});

test('disabled Gemini trigger returns without needing a key or database', async () => {
  const previous = process.env.GEMINI_ENABLED;
  process.env.GEMINI_ENABLED = 'false';
  try {
    await handlers.onGeminiMessageCreated.run({
      params: { conversationId: 'synthetic-conversation', messageId: 'synthetic-message' },
    });
  } finally {
    if (previous === undefined) delete process.env.GEMINI_ENABLED;
    else process.env.GEMINI_ENABLED = previous;
  }
});
