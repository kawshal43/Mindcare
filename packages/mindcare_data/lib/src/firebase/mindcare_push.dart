import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'firebase_connection.dart';
import 'push_open_stub.dart' if (dart.library.js_interop) 'push_open_web.dart'
    as push_open;

enum PushSetupStatus { enabled, permissionDenied, inAppOnly }

class MindCarePush {
  MindCarePush(
      {FirebaseMessaging? messaging,
      FirebaseFunctions? functions,
      FirebaseAuth? auth,
      bool adminAudience = false,
      bool? useEmulators})
      : _adminAudience = adminAudience,
        _useEmulators = useEmulators ?? FirebaseConnection.useEmulators,
        _messaging = messaging ??
            ((useEmulators ?? FirebaseConnection.useEmulators)
                ? null
                : FirebaseMessaging.instance),
        _functions = functions ?? FirebaseConnection.functions,
        _auth = auth ?? FirebaseConnection.auth;

  final bool _useEmulators;
  final bool _adminAudience;
  final FirebaseMessaging? _messaging;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;
  // Serialize SDK actions across accounts while their bounded waits are active.
  // A timeout cannot cancel native SDK work that is still running.
  static Future<void> _lastDeviceAction = Future<void>.value();

  Future<PushSetupStatus> enable() async {
    if (_useEmulators) {
      return PushSetupStatus.inAppOnly;
    }
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Sign in before enabling device notifications.');
    }
    try {
      final settings = await _messaging!.requestPermission();
      if (!_allowed(settings)) {
        return PushSetupStatus.permissionDenied;
      }
      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.iOS &&
          await _messaging.getAPNSToken() == null) {
        return PushSetupStatus.inAppOnly;
      }
      if (kIsWeb &&
          const String.fromEnvironment('FIREBASE_WEB_PUSH_KEY').isEmpty) {
        return PushSetupStatus.inAppOnly;
      }
      final installationId = await _registerWithSdk(uid);
      if (installationId == null || _auth.currentUser?.uid != uid) {
        return PushSetupStatus.inAppOnly;
      }
      await _registerDevice(installationId);
      return PushSetupStatus.enabled;
    } catch (_) {
      throw StateError(
          'Device notifications could not be enabled. Use the in-app list and retry later.');
    }
  }

  Future<void> refreshRegistration() async {
    if (_useEmulators || _auth.currentUser == null) return;
    final uid = _auth.currentUser!.uid;
    final settings = await _messaging!.getNotificationSettings();
    if (!_allowed(settings)) return;
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        await _messaging.getAPNSToken() == null) {
      return;
    }
    if (kIsWeb &&
        const String.fromEnvironment('FIREBASE_WEB_PUSH_KEY').isEmpty) {
      return;
    }
    final installationId = await _registerWithSdk(uid);
    if (installationId != null && _auth.currentUser?.uid == uid) {
      await _registerDevice(installationId);
    }
  }

  Stream<String> get openedNotificationIds {
    // The local web bridge works without FCM or a permission request in demos.
    if (kIsWeb) return push_open.webOpenedNotificationIds;
    if (_useEmulators) return const Stream.empty();
    return FirebaseMessaging.onMessageOpenedApp
        .map((message) => _validNotificationId(message.data['notificationId']))
        .where((id) => id.isNotEmpty);
  }

  Stream<String> get registeredDeviceIds {
    if (_useEmulators) return const Stream.empty();
    return _messaging!.onRegistered;
  }

  Future<void> registerRefreshedDevice(String installationId) async {
    if (!_useEmulators && _auth.currentUser != null) {
      await _registerDevice(installationId);
    }
  }

  Future<String?> initialNotificationId() async {
    if (kIsWeb) {
      final id =
          _validNotificationId(Uri.base.queryParameters['notificationId']);
      return id.isEmpty ? null : id;
    }
    if (_useEmulators) return null;
    final message = await _messaging!.getInitialMessage();
    if (message == null) return null;
    final id = _validNotificationId(message.data['notificationId']);
    return id.isEmpty ? null : id;
  }

  Future<void> disable() async {
    final uid = _auth.currentUser?.uid;
    if (_useEmulators || uid == null) return;
    final installationId = await _queuedDeviceEvent(
        _messaging!.onUnregistered, _messaging.unregister, uid);
    if (installationId == null || _auth.currentUser?.uid != uid) return;
    await _functions
        .httpsCallable('unregisterDevice')
        .call({'installationId': installationId});
  }

  String _validNotificationId(Object? id) {
    if (id is! String || !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id)) {
      return '';
    }
    return id;
  }

  bool _allowed(NotificationSettings settings) {
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  Future<String?> _registerWithSdk(String uid) {
    const webKey = String.fromEnvironment('FIREBASE_WEB_PUSH_KEY');
    return _queuedDeviceEvent(
        _messaging!.onRegistered,
        () => _messaging.register(
            vapidKey: kIsWeb ? webKey : null,
            serviceWorkerScriptPath: kIsWeb ? _webWorkerPath() : null),
        uid);
  }

  Future<String?> _queuedDeviceEvent(
      Stream<String> events, Future<void> Function() action, String uid) async {
    final previousAction = _lastDeviceAction;
    final completion = Completer<void>();
    _lastDeviceAction = completion.future;
    try {
      await previousAction;
      if (_auth.currentUser?.uid != uid) return null;
      final installationId = await _deviceEvent(events, action);
      if (_auth.currentUser?.uid != uid) return null;
      return installationId;
    } finally {
      completion.complete();
    }
  }

  Future<String> _deviceEvent(
      Stream<String> events, Future<void> Function() action) async {
    final completion = Completer<String>();
    // Listen before requesting registration so a fast device callback is not lost.
    final subscription = events.listen((id) {
      if (!completion.isCompleted && id.isNotEmpty) completion.complete(id);
    }, onError: (Object _) {
      if (!completion.isCompleted) completion.complete('');
    });
    try {
      await action().timeout(const Duration(seconds: 10));
      final id = await completion.future.timeout(const Duration(seconds: 10));
      if (id.isEmpty) {
        throw StateError('Device registration failed.');
      }
      return id;
    } finally {
      await subscription.cancel();
    }
  }

  Future<void> _registerDevice(String installationId) async {
    var platform = 'web';
    if (!kIsWeb) platform = defaultTargetPlatform.name;
    await _functions
        .httpsCallable(
            _adminAudience ? 'registerAdminDevice' : 'registerDevice')
        .call({'installationId': installationId, 'platform': platform});
  }

  String _webWorkerPath() {
    final options = _auth.app.options;
    return Uri(path: 'firebase-messaging-sw.js', queryParameters: {
      'apiKey': options.apiKey,
      'appId': options.appId,
      'projectId': options.projectId,
      'messagingSenderId': options.messagingSenderId,
    }).toString();
  }

  static Future<void> removeCurrentDevice() async {
    if (FirebaseConnection.useEmulators) return;
    try {
      await MindCarePush().disable().timeout(const Duration(seconds: 5));
    } catch (_) {
      // Logout remains available if device unregistration or its server cleanup fails.
    }
  }
}
