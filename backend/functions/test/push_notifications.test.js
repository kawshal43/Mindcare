const assert = require('node:assert/strict');
const test = require('node:test');
const {
  installationIdFrom,
  deviceKeyFor,
  deliveryKeyFor,
  genericPushMessage,
} = require('../src/push_notifications');

test('registration accepts bounded opaque FIDs and rejects identity choices', () => {
  const installationId = 'SyntheticFID000000000001';
  assert.equal(installationIdFrom({ installationId, platform: 'web' }, true), installationId);
  for (const data of [
    { installationId: 'short' },
    { installationId: '../invalid-installation' },
    { installationId: 'x'.repeat(201) },
    { installationId, uid: 'another-user' },
  ]) {
    assert.throws(() => installationIdFrom(data, true), { code: 'invalid-argument' });
  }
});

test('device IDs are stable hashes without storing the FID in document paths', () => {
  const first = deviceKeyFor('SyntheticFID000000000001');
  assert.match(first, /^[a-f0-9]{64}$/);
  assert.equal(first, deviceKeyFor('SyntheticFID000000000001'));
  assert.notEqual(first, deviceKeyFor('SyntheticFID000000000002'));
});

test('delivery IDs include both the recipient and notification identity', () => {
  assert.equal(deliveryKeyFor('student-demo', 'sample'), deliveryKeyFor('student-demo', 'sample'));
  assert.notEqual(deliveryKeyFor('student-demo', 'sample'), deliveryKeyFor('counsellor-demo', 'sample'));
});

test('FCM payload uses fid and generic text with an opaque notification ID only', () => {
  assert.deepEqual(genericPushMessage('SyntheticFID000000000001', 'opaque-notification'), {
    fid: 'SyntheticFID000000000001',
    notification: { title: 'MindCare update', body: 'Open MindCare to view an update.' },
    data: { notificationId: 'opaque-notification' },
  });
});
