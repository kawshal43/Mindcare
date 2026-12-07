const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const root = path.resolve(__dirname, '../../..');

function loadWorker(app, { windows = [], query = '' } = {}) {
  const listeners = {};
  const messages = [];
  const opened = [];
  const imported = [];
  let focused = 0;
  let navigated = 0;
  const scope = 'https://mindcare.example/app/';
  const context = {
    URL,
    self: {
      registration: { scope },
      location: { href: `${scope}firebase-messaging-sw.js${query}` },
      addEventListener: (name, listener) => { listeners[name] = listener; },
    },
    clients: {
      matchAll: async () => windows.map((url) => ({
        url,
        postMessage: (message) => messages.push(message),
        focus: async () => { focused++; },
        navigate: async () => { navigated++; },
      })),
      openWindow: async (url) => { opened.push(url); },
    },
    importScripts: (...urls) => imported.push(...urls),
    firebase: { initializeApp: () => {}, messaging: () => {} },
  };
  const source = fs.readFileSync(path.join(root, 'apps', app, 'web', 'firebase-messaging-sw.js'), 'utf8');
  vm.runInNewContext(source, context);
  return {
    messages, opened, imported,
    get focused() { return focused; },
    get navigated() { return navigated; },
    async click(data) {
      let stopped = false;
      let closed = false;
      let work;
      listeners.notificationclick({
        notification: { data, close: () => { closed = true; } },
        stopImmediatePropagation: () => { stopped = true; },
        waitUntil: (future) => { work = future; },
      });
      await work;
      return { stopped, closed };
    },
  };
}

for (const app of ['student_app', 'counsellor_app', 'admin_dashboard']) {
  test(`${app}: an existing app receives only the ID without reload or draft loss`, async () => {
    const worker = loadWorker(app, { windows: ['https://mindcare.example/app/#/chat'] });
    const result = await worker.click({ FCM_MSG: { data: { notificationId: 'notice_123-abc' } } });
    assert.deepEqual(result, { stopped: true, closed: true });
    assert.equal(worker.messages.length, 1);
    assert.equal(worker.messages[0].type, 'mindcare-notification-open');
    assert.equal(worker.messages[0].notificationId, 'notice_123-abc');
    assert.deepEqual(Object.keys(worker.messages[0]).sort(), ['notificationId', 'type']);
    assert.equal(worker.focused, 1);
    assert.equal(worker.navigated, 0);
    assert.deepEqual(worker.opened, []);
    assert.deepEqual(worker.imported, []);
  });

  test(`${app}: a cold open uses a scoped URL, ignoring unrelated or lookalike windows`, async () => {
    const worker = loadWorker(app, { windows: [
      'https://elsewhere.example/app/',
      'https://mindcare.example/application/',
      'https://mindcare.example/other/',
    ] });
    await worker.click({ notificationId: 'notice-1' });
    assert.deepEqual(worker.opened, ['https://mindcare.example/app/?notificationId=notice-1']);
    assert.deepEqual(worker.messages, []);
    assert.equal(worker.navigated, 0);
  });

  test(`${app}: malformed IDs are stopped and closed before the SDK can handle them`, async () => {
    const worker = loadWorker(app, { windows: ['https://mindcare.example/app/'] });
    for (const id of [undefined, null, 3, '', '../private', 'with space', 'x'.repeat(129), 'a?b', 'a.b']) {
      assert.deepEqual(await worker.click({ notificationId: id }), { stopped: true, closed: true });
    }
    assert.deepEqual(worker.messages, []);
    assert.deepEqual(worker.opened, []);
    assert.equal(worker.focused, 0);
  });

  test(`${app}: demo worker configuration does not import Firebase or contact FCM`, () => {
    const query = '?apiKey=synthetic&appId=synthetic&projectId=demo-mindcare&messagingSenderId=123';
    assert.deepEqual(loadWorker(app, { query }).imported, []);
  });
}
