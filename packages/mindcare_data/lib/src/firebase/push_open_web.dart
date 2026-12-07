import 'dart:async';
import 'dart:js_interop';

@JS('navigator.serviceWorker')
external _ServiceWorkerContainer? get _serviceWorkers;

@JS('document.baseURI')
external JSString get _documentBaseUri;

extension type _ServiceWorkerContainer(JSObject _) implements JSObject {
  external void addEventListener(JSString type, JSFunction listener);
  external void removeEventListener(JSString type, JSFunction listener);
}

extension type _WorkerMessageEvent(JSObject _) implements JSObject {
  external JSString get origin;
  external JSAny? get source;
  external JSAny? get data;
}

extension type _ServiceWorker(JSObject _) implements JSObject {
  external JSString get scriptURL;
}

extension type _PushOpenData(JSObject _) implements JSObject {
  external JSAny? get type;
  external JSAny? get notificationId;
}

Stream<String> get webOpenedNotificationIds {
  final workers = _serviceWorkers;
  if (workers == null) return const Stream.empty();

  final expectedWorker =
      Uri.parse(_documentBaseUri.toDart).resolve('firebase-messaging-sw.js');
  late StreamController<String> controller;
  final listener = ((_WorkerMessageEvent event) {
    // Window messages and other service workers cannot choose a private route.
    if (event.origin.toDart != expectedWorker.origin ||
        event.source == null ||
        !event.source.instanceOfString('ServiceWorker')) {
      return;
    }
    final source = _ServiceWorker(event.source as JSObject);
    final workerUri = Uri.tryParse(source.scriptURL.toDart);
    if (workerUri == null ||
        workerUri.origin != expectedWorker.origin ||
        workerUri.path != expectedWorker.path) {
      return;
    }
    final data = event.data;
    if (data == null || !data.isA<JSObject>()) return;
    final fields = _PushOpenData(data as JSObject);
    final type = fields.type;
    final id = fields.notificationId;
    if (type == null ||
        !type.isA<JSString>() ||
        (type as JSString).toDart != 'mindcare-notification-open' ||
        id == null ||
        !id.isA<JSString>()) {
      return;
    }
    final notificationId = (id as JSString).toDart;
    if (RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(notificationId)) {
      controller.add(notificationId);
    }
  }).toJS;

  controller = StreamController<String>(
    onListen: () => workers.addEventListener('message'.toJS, listener),
    onCancel: () => workers.removeEventListener('message'.toJS, listener),
  );
  return controller.stream;
}
