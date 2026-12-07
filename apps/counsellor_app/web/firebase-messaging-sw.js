self.addEventListener('notificationclick', (event) => {
  const notificationData = event.notification.data || {};
  const payloadData = notificationData.FCM_MSG?.data || {};
  const notificationId = notificationData.notificationId || payloadData.notificationId;
  if (typeof notificationId !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(notificationId)) {
    return;
  }
  event.stopImmediatePropagation();
  event.notification.close();
  const destination = new URL(self.registration.scope);
  destination.searchParams.set('notificationId', notificationId);
  event.waitUntil((async () => {
    const windows = await clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const windowClient of windows) {
      if (windowClient.url.startsWith(self.registration.scope)) {
        await windowClient.navigate(destination.href);
        return windowClient.focus();
      }
    }
    return clients.openWindow(destination.href);
  })());
});

const parameters = new URL(self.location.href).searchParams;
const firebaseConfig = {
  apiKey: parameters.get('apiKey'),
  appId: parameters.get('appId'),
  projectId: parameters.get('projectId'),
  messagingSenderId: parameters.get('messagingSenderId'),
};
if (Object.values(firebaseConfig).every((value) => typeof value === 'string' && value.length > 0)
    && !firebaseConfig.projectId.startsWith('demo-')) {
  importScripts('https://www.gstatic.com/firebasejs/13.3.0/firebase-app-compat.js');
  importScripts('https://www.gstatic.com/firebasejs/13.3.0/firebase-messaging-compat.js');
  firebase.initializeApp(firebaseConfig);
  firebase.messaging();
}
