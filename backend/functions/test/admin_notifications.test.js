const assert = require('node:assert/strict');
const { test } = require('node:test');
const { isActiveAdmin } = require('../src/admin_access');
const { adminEventIdFor, notifyAdminEvent } = require('../src/admin_notifications');
const { deliveryKeyFor } = require('../src/push_notifications');

test('only an enabled actual admin claim qualifies for administrative delivery', () => {
  assert.equal(isActiveAdmin({ uid: 'demo', disabled: false, customClaims: { admin: true } }), true);
  for (const account of [null, {}, { customClaims: { admin: 'true' } },
    { disabled: true, customClaims: { admin: true } }, { customClaims: { role: 'admin' } }]) {
    assert.equal(isActiveAdmin(account), false);
  }
});

test('administrative IDs distinguish resource edits and audiences without embedding identities', () => {
  const id = adminEventIdFor('resource', 'synthetic-resource', 'event-1');
  assert.match(id, /^[a-f0-9]{64}$/);
  assert.equal(id, adminEventIdFor('resource', 'synthetic-resource', 'event-1'));
  assert.notEqual(id, adminEventIdFor('resource', 'synthetic-resource', 'event-2'));
  assert.notEqual(id, adminEventIdFor('account', 'synthetic-resource', 'event-1'));
  assert.notEqual(deliveryKeyFor('same-demo-uid', id), deliveryKeyFor('same-demo-uid', id, 'admin'));
  for (const values of [['message', 'sample', 'event'], ['account', '../invalid', 'event'],
    ['resource', 'sample', ''], ['resource', 'sample', null]]) {
    assert.throws(() => adminEventIdFor(...values), TypeError);
  }
});

test('fanout paginates, rechecks current claims and preserves read state on event retries', async () => {
  const records = new Map();
  const pageTokens = [];
  const first = { uid: 'admin-one', customClaims: { admin: true } };
  const revoked = { uid: 'admin-revoked', customClaims: { admin: true } };
  const second = { uid: 'admin-two', customClaims: { admin: true } };
  const auth = {
    async listUsers(maximum, pageToken) {
      assert.equal(maximum, 1000);
      pageTokens.push(pageToken);
      return pageToken ? { users: [second] } : { users: [first, revoked, { uid: 'student' }], pageToken: 'next' };
    },
    async getUser(uid) {
      if (uid === revoked.uid) return { uid, customClaims: {} };
      return uid === first.uid ? first : second;
    },
  };
  const firestore = {
    collection(name) {
      assert.equal(name, 'adminNotifications');
      return { doc: (uid) => ({ collection: () => ({ doc: (id) => ({ path: `${uid}/${id}` }) }) }) };
    },
    async runTransaction(callback) {
      return callback({
        get: async (reference) => ({ exists: records.has(reference.path) }),
        create: (reference, data) => records.set(reference.path, data),
      });
    },
  };
  const result = await notifyAdminEvent('account', 'synthetic-target', 'event-one', { auth, firestore });
  assert.equal(result.createdCount, 2);
  assert.deepEqual(pageTokens, [undefined, 'next']);
  const saved = records.get(`${first.uid}/${result.notificationId}`);
  assert.deepEqual(Object.keys(saved).sort(), ['body', 'createdAt', 'isRead', 'pushStatus', 'targetId', 'title', 'type']);
  saved.isRead = true;
  saved.pushStatus = 'accepted';
  assert.equal((await notifyAdminEvent('account', 'synthetic-target', 'event-one', { auth, firestore })).createdCount, 0);
  assert.equal(saved.isRead, true);
  assert.equal(saved.pushStatus, 'accepted');
});

test('fanout leaves partial writes retryable without overwriting earlier items', async () => {
  const saved = new Map();
  const users = [{ uid: 'one', customClaims: { admin: true } }, { uid: 'two', customClaims: { admin: true } }];
  const auth = { listUsers: async () => ({ users }), getUser: async (uid) => users.find((user) => user.uid === uid) };
  let fail = true;
  const firestore = {
    collection: () => ({ doc: (uid) => ({ collection: () => ({ doc: (id) => ({ key: `${uid}/${id}`, uid }) }) }) }),
    async runTransaction(callback) {
      return callback({
        async get(reference) {
          if (reference.uid === 'two' && fail) throw new Error('Synthetic temporary store failure');
          return { exists: saved.has(reference.key) };
        },
        create: (reference, data) => saved.set(reference.key, data),
      });
    },
  };
  await assert.rejects(notifyAdminEvent('resource', 'demo', 'event', { auth, firestore }));
  assert.equal(saved.size, 1);
  const first = [...saved.values()][0];
  first.isRead = true;
  fail = false;
  assert.equal((await notifyAdminEvent('resource', 'demo', 'event', { auth, firestore })).createdCount, 1);
  assert.equal(saved.size, 2);
  assert.equal(first.isRead, true);
});
