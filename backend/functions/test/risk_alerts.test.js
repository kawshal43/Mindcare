const assert = require('node:assert/strict');
const test = require('node:test');
const { decidePrototypeFlag, messageKeyFor, notificationData } = require('../src/risk_alerts');

const settings = {
  enabled: true,
  keywords: ['demo review'],
  detectorVersion: 'keywords-demo-v1',
};

test('prototype flags only configured phrases and records the actual detector version', () => {
  assert.deepEqual(decidePrototypeFlag('An ordinary synthetic message.', settings), {
    status: 'no_match', detectorVersion: 'keywords-demo-v1',
  });
  assert.deepEqual(decidePrototypeFlag('Please run a DEMO REVIEW.', settings), {
    status: 'matched', detectorVersion: 'keywords-demo-v1',
  });
  assert.equal(decidePrototypeFlag('Please run a demo review.', {
    ...settings, keywords: ['different synthetic phrase'],
  }).status, 'no_match');
});

test('missing or disabled configuration never supplies a default lexicon', () => {
  assert.deepEqual(decidePrototypeFlag('demo review', undefined), {
    status: 'not_configured', detectorVersion: null,
  });
  assert.deepEqual(decidePrototypeFlag('demo review', { enabled: false }), {
    status: 'disabled', detectorVersion: null,
  });
});

test('malformed configuration produces a generic failure status without a flag', () => {
  const invalidSettings = [
    {},
    { ...settings, enabled: 'yes' },
    { ...settings, detectorVersion: '' },
    { ...settings, keywords: [] },
    { ...settings, keywords: ['demo review', null] },
    { ...settings, keywords: ['  '] },
    { ...settings, keywords: ['x'.repeat(201)] },
  ];
  for (const configuration of invalidSettings) {
    assert.deepEqual(decidePrototypeFlag('demo review', configuration), {
      status: 'configuration_error', detectorVersion: null,
    });
  }
});

test('message keys are stable and cannot confuse concatenated ID pairs', () => {
  const first = messageKeyFor('ab', 'c');
  assert.equal(first, messageKeyFor('ab', 'c'));
  assert.match(first, /^[a-f0-9]{64}$/);
  assert.notEqual(first, messageKeyFor('a', 'bc'));
});

test('durable notification previews contain generic text and routing references only', () => {
  for (const type of ['message', 'alert']) {
    const notification = notificationData(type, 'sample-conversation', 'sample-alert');
    assert.deepEqual(Object.keys(notification).sort(), [
      'alertId', 'body', 'conversationId', 'createdAt', 'isRead', 'pushStatus', 'title', 'type',
    ]);
    assert.equal(notification.body, `Sign in to ${type === 'alert' ? 'review' : 'view'} a support update.`);
    assert.equal(notification.isRead, false);
    assert.equal(notification.pushStatus, 'pending');
  }
});
