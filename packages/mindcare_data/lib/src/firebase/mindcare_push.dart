import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'firebase_connection.dart';

enum PushSetupStatus { enabled, permissionDenied, inAppOnly }

class MindCarePush {
  MindCarePush(
      {FirebaseMessaging? messaging,
      FirebaseFunctions? functions,
      FirebaseAuth? auth,
      bool? useEmulators})
      : _useEmulators = useEmulators ?? FirebaseConnection.useEmulators,
        _messaging = messaging ??
            ((useEmulators ?? FirebaseConnection.useEmulators)
                ? null
                : FirebaseMessaging.instance),
        _functions = functions ?? FirebaseConnection.functions,
        _auth = auth ?? FirebaseConnection.auth;

  final bool _useEmulators;
  final FirebaseMessaging? _messaging;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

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
      final installationId = await _registerWithSdk();
      if (_auth.currentUser?.uid != uid) {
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
    final installationId = await _registerWithSdk();
    if (_auth.currentUser?.uid == uid) {
      await _registerDevice(installationId);
    }
  }

  Stream<String> get openedNotificationIds {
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
    if (_useEmulators) return null;
    if (kIsWeb) {
      final id =
          _validNotificationId(Uri.base.queryParameters['notificationId']);
      if (id.isNotEmpty) return id;
    }
    final message = await _messaging!.getInitialMessage();
    if (message == null) return null;
    final id = _validNotificationId(message.data['notificationId']);
    return id.isEmpty ? null : id;
  }

  Future<void> disable() async {
    if (_useEmulators) return;
    final installationId =
        await _deviceEvent(_messaging!.onUnregistered, _messaging.unregister);
    await _functions
        .httpsCallable('unregisterDevice')
        .call({'installationId': installationId});
  }

  String _validNotificationId(Object? id) {
    if (id is! String || id.isEmpty || id.length > 128 || id.contains('/')) {
      return '';
    }
    return id;
  }

  bool _allowed(NotificationSettings settings) {
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  Future<String> _registerWithSdk() {
    const webKey = String.fromEnvironment('FIREBASE_WEB_PUSH_KEY');
    return _deviceEvent(
        _messaging!.onRegistered,
        () => _messaging.register(
            vapidKey: kIsWeb ? webKey : null,
            serviceWorkerScriptPath: kIsWeb ? _webWorkerPath() : null));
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
        .httpsCallable('registerDevice')
        .call({'installationId': installationId, 'platform': platform});
  }

  String _webWorkerPath() {
    final options = FirebaseConnection.app.options;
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
