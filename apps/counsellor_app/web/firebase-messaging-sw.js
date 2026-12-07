self.addEventListener('notificationclick', (event) => {
  event.stopImmediatePropagation();
  event.notification.close();
  const notificationData = event.notification.data || {};
  const payloadData = notificationData.FCM_MSG?.data || {};
  const notificationId = notificationData.notificationId || payloadData.notificationId;
  if (typeof notificationId !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(notificationId)) {
    return;
  }
  const destination = new URL(self.registration.scope);
  destination.searchParams.set('notificationId', notificationId);
  event.waitUntil((async () => {
    const windows = await clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const windowClient of windows) {
      const clientUrl = new URL(windowClient.url);
      if (clientUrl.origin === destination.origin
          && clientUrl.pathname.startsWith(destination.pathname)) {
        // Let the running app check ownership and handle any unsaved draft.
        windowClient.postMessage({ type: 'mindcare-notification-open', notificationId });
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
