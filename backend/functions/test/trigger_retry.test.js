const assert = require('node:assert/strict');
const { after, test } = require('node:test');
const { deleteApp, getApps } = require('firebase-admin/app');

process.env.GCLOUD_PROJECT = 'demo-mindcare';
process.env.FIREBASE_CONFIG = JSON.stringify({ projectId: 'demo-mindcare' });
const handlers = require('../src/index');

after(async () => {
  for (const app of getApps()) {
    await deleteApp(app);
  }
});

for (const name of ['onMessageCreated', 'syncCounsellorDirectory', 'onNotificationCreated',
  'onAdminNotificationCreated', 'onAdminAccountActivityCreated', 'onAdminResourceWritten']) {
  test(`${name} declares failed-event retries in actual Firebase deployment metadata`, () => {
    const endpoint = handlers[name].__endpoint;
    assert.ok(endpoint.eventTrigger);
    assert.equal(endpoint.eventTrigger.retry, true);
    assert.equal(endpoint.eventTrigger.eventFilters.database, '(default)');
  });
}
