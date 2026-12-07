const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { deleteApp, initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { adminEventIdFor } = require('../src/admin_notifications');
const { deviceKeyFor, deliveryKeyFor } = require('../src/push_notifications');

const authUrl = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const functionsUrl = 'http://127.0.0.1:5001/demo-mindcare/us-central1';
const firestoreUrl = 'http://127.0.0.1:8080/v1/projects/demo-mindcare/databases/(default)/documents';
const suffix = Date.now().toString();
const activityId = `admin-notification-runtime-${suffix}`;
const resourceId = `admin-resource-runtime-${suffix}`;
const installationId = `SyntheticAdminRuntimeFID${suffix}`;
const notificationIds = new Set();
let app;
let firestore;
let adminToken;
let studentToken;
let originalPreference;

function requestOptions(token, body) {
  return { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` }, body: JSON.stringify(body) };
}

async function signIn(email) {
  const response = await fetch(`${authUrl}/accounts:signInWithPassword?key=demo-key`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: 'MindCareDemo123!', returnSecureToken: true }),
  });
  assert.equal(response.ok, true);
  return (await response.json()).idToken;
}

async function call(name, token, data) {
  const response = await fetch(`${functionsUrl}/${name}`, requestOptions(token, { data }));
  assert.equal(response.ok, true);
  return (await response.json()).result;
}

async function waitForItem(id, expectedStatus) {
  const reference = firestore.collection('adminNotifications').doc('admin-demo').collection('items').doc(id);
  for (let attempt = 0; attempt < 60; attempt++) {
    const snapshot = await reference.get();
    if (snapshot.exists && snapshot.data().pushStatus === expectedStatus) return snapshot;
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  throw new Error('The admin notification trigger did not finish the expected local status.');
}

async function resourceItems(count) {
  for (let attempt = 0; attempt < 60; attempt++) {
    const items = await firestore.collection('adminNotifications').doc('admin-demo').collection('items')
      .where('targetId', '==', resourceId).get();
    if (items.size === count && items.docs.every((item) => item.data().pushStatus === 'emulator')) return items;
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  throw new Error('The resource events did not create the expected distinct admin notifications.');
}

before(async () => {
  if (process.env.GCLOUD_PROJECT !== 'demo-mindcare'
    || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099'
    || process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8080') {
    throw new Error('Runtime tests require the local demo-mindcare emulators and seeded accounts.');
  }
  app = initializeApp({ projectId: 'demo-mindcare' });
  firestore = getFirestore(app);
  [adminToken, studentToken] = await Promise.all([signIn('admin@mindcare.test'), signIn('student@mindcare.test')]);
  originalPreference = await firestore.collection('adminPreferences').doc('admin-demo').get();
  await firestore.collection('adminPreferences').doc('admin-demo').set({ notificationsEnabled: true, updatedAt: FieldValue.serverTimestamp() });
});

after(async () => {
  if (app) {
    await firestore.collection('accountActivity').doc(activityId).delete();
    await firestore.collection('supportResources').doc(resourceId).delete();
    await firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId)).delete();
    for (const parent of await firestore.collection('adminNotifications').listDocuments()) {
      for (const id of notificationIds) {
        await parent.collection('items').doc(id).delete();
        await firestore.collection('pushDeliveries').doc(deliveryKeyFor(parent.id, id, 'admin')).delete();
      }
    }
    if (originalPreference?.exists) await originalPreference.ref.set(originalPreference.data());
    else await firestore.collection('adminPreferences').doc('admin-demo').delete();
    await deleteApp(app);
  }
});

test('actual admin registration and account-event triggers preserve private ownership and generic records', async () => {
  assert.equal((await call('registerAdminDevice', adminToken, { installationId, platform: 'web' })).registered, true);
  const device = await firestore.collection('deviceRegistrations').doc(deviceKeyFor(installationId)).get();
  assert.equal(device.data().uid, 'admin-demo');
  assert.equal(device.data().audience, 'admin');
  const denied = await fetch(`${functionsUrl}/registerAdminDevice`, requestOptions(studentToken, { data: { installationId, platform: 'web' } }));
  assert.equal(denied.status, 403);
  const chosenOwner = await fetch(`${functionsUrl}/registerAdminDevice`, requestOptions(adminToken, { data: { installationId, platform: 'web', uid: 'student-demo' } }));
  assert.equal(chosenOwner.status, 400);

  const id = adminEventIdFor('account', 'student-demo', activityId);
  notificationIds.add(id);
  await firestore.collection('accountActivity').doc(activityId).set({
    action: 'accountEnabled', actorUid: 'admin-demo', accountUid: 'student-demo', createdAt: FieldValue.serverTimestamp(),
  });
  const item = await waitForItem(id, 'emulator');
  assert.equal(item.data().type, 'account');
  assert.equal(item.data().targetId, 'student-demo');
  assert.equal(item.data().body, 'Open MindCare to view an administrative update.');
  assert.equal(item.data().isRead, false);
  const ownerRead = await fetch(`${firestoreUrl}/adminNotifications/admin-demo/items/${id}`, { headers: { Authorization: `Bearer ${adminToken}` } });
  const otherRead = await fetch(`${firestoreUrl}/adminNotifications/admin-demo/items/${id}`, { headers: { Authorization: `Bearer ${studentToken}` } });
  assert.equal(ownerRead.status, 200);
  assert.equal(otherRead.status, 403);
});

test('automatic resource create/edit/delete events each create an admin update with a distinct ID', async () => {
  const reference = firestore.collection('supportResources').doc(resourceId);
  await reference.set({ title: 'Synthetic runtime resource', description: 'Synthetic administrative fixture',
    category: 'Demo', link: '', published: false, updatedAt: FieldValue.serverTimestamp() });
  await resourceItems(1);
  await reference.update({ published: true, updatedAt: FieldValue.serverTimestamp() });
  await resourceItems(2);
  await reference.delete();
  const items = await resourceItems(3);
  for (const item of items.docs) {
    notificationIds.add(item.id);
    assert.equal(item.data().type, 'resource');
    assert.equal(item.data().targetId, resourceId);
    assert.equal(item.data().title, 'MindCare update');
    assert.equal(item.data().isRead, false);
  }
});
