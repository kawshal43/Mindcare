const assert = require('node:assert/strict');
const { test } = require('node:test');
const { authValidAfterSeconds, profileAuthValidAfterSeconds, requireCurrentSession } = require('../src/auth_session');

const account = { tokensValidAfterTime: '2026-12-07T10:00:00.900Z' };
const cutoff = Math.floor(Date.parse(account.tokensValidAfterTime) / 1000);
const requestAt = (time) => ({ auth: { token: { auth_time: time } } });

test('session comparison uses Auth second precision and accepts a fresh equal-time token', () => {
  assert.equal(authValidAfterSeconds(account), cutoff);
  assert.equal(requireCurrentSession(requestAt(cutoff), account), cutoff);
  assert.equal(requireCurrentSession(requestAt(cutoff + 1), account), cutoff);
  assert.throws(() => requireCurrentSession(requestAt(cutoff - 1), account), { code: 'unauthenticated' });
});

test('legacy profiles remain compatible while a higher stored cutoff still applies', () => {
  assert.equal(profileAuthValidAfterSeconds({}), 0);
  assert.equal(requireCurrentSession(requestAt(cutoff), account, {}), cutoff);
  assert.throws(() => requireCurrentSession(requestAt(cutoff), account, {
    authValidAfterSeconds: cutoff + 10,
  }), { code: 'unauthenticated' });
  assert.equal(requireCurrentSession(requestAt(cutoff + 10), account, {
    authValidAfterSeconds: cutoff + 10,
  }), cutoff + 10);
});

test('missing or malformed authentication time cannot authorize a session', () => {
  for (const time of [undefined, null, '123', -1, 1.5, NaN, Infinity]) {
    assert.throws(() => requireCurrentSession(requestAt(time), account), { code: 'unauthenticated' });
  }
});

test('malformed stored cutoffs fail closed rather than being treated as legacy profiles', () => {
  for (const value of [null, '123', -1, 1.5, NaN, Infinity]) {
    assert.throws(() => requireCurrentSession(requestAt(cutoff), account, {
      authValidAfterSeconds: value,
    }), { code: 'failed-precondition' });
  }
});

test('missing or malformed Auth revocation metadata cannot silently disable checking', () => {
  for (const value of [undefined, null, '', 'invalid', '1960-01-01T00:00:00Z']) {
    assert.throws(() => authValidAfterSeconds({ tokensValidAfterTime: value }), { code: 'unavailable' });
  }
});
