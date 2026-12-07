import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_data/mindcare_data.dart';

void main() {
  late _Auth auth;
  late _Messaging messaging;
  late _Functions functions;
  late MindCarePush push;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    auth = _Auth();
    messaging = _Messaging();
    functions = _Functions();
    push = MindCarePush(
        auth: auth,
        messaging: messaging,
        functions: functions,
        useEmulators: false);
  });
  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await messaging.registrations.close();
    await messaging.unregistrations.close();
  });

  test('the demo never requests real device notification permission', () async {
    final demo = MindCarePush(
        auth: auth,
        functions: functions,
        messaging: messaging,
        useEmulators: true);
    expect(await demo.enable(), PushSetupStatus.inAppOnly);
    expect(messaging.permissionCalls, 0);
    expect(functions.calls, isEmpty);
  });
  test('denied permission keeps in-app delivery available without registering',
      () async {
    messaging.status = AuthorizationStatus.denied;
    expect(await push.enable(), PushSetupStatus.permissionDenied);
    expect(messaging.registrationCalls, 0);
    expect(functions.calls, isEmpty);
  });

  test(
      'Apple registration waits for an APNs identifier instead of failing startup',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await push.enable(), PushSetupStatus.inAppOnly);
    expect(messaging.registrationCalls, 0);
  });
  test('registers only a token and platform after explicit permission',
      () async {
    expect(await push.enable(), PushSetupStatus.enabled);
    expect(functions.calls.single,
        {'installationId': 'synthetic-installation-id', 'platform': 'android'});
  });
  test(
      'account switching while obtaining a token cannot register the old session',
      () async {
    messaging.onRegister = () => auth.user = null;
    expect(await push.enable(), PushSetupStatus.inAppOnly);
    expect(functions.calls, isEmpty);
  });
  test('a registration failure gives a safe fallback message', () async {
    functions.failure = StateError('Internal server details');
    await expectLater(
        push.enable(),
        throwsA(isA<StateError>().having(
            (error) => error.message,
            'message',
            allOf(
                contains('in-app list'), isNot(contains('Internal server'))))));
  });

  test(
      'an SDK registration event error is handled without exposing its details',
      () async {
    messaging.onRegister = () =>
        messaging.registrations.addError(StateError('Internal SDK details'));
    await expectLater(
        push.enable(),
        throwsA(isA<StateError>().having((error) => error.message, 'message',
            isNot(contains('Internal SDK')))));
  });
  test(
      'token refresh never asks for permission or registers a signed-out account',
      () async {
    await push.refreshRegistration();
    expect(messaging.permissionCalls, 0);
    expect(functions.calls, hasLength(1));
    auth.user = null;
    await push.registerRefreshedDevice('another-synthetic-device');
    expect(functions.calls, hasLength(1));
  });
  test('initial notification routing accepts only bounded document IDs',
      () async {
    messaging.initialMessage =
        const RemoteMessage(data: {'notificationId': '../private/path'});
    expect(await push.initialNotificationId(), isNull);
    messaging.initialMessage =
        const RemoteMessage(data: {'notificationId': 'update-1'});
    expect(await push.initialNotificationId(), 'update-1');
  });

  test(
      'unregistration captures the device ID before removing its owner binding',
      () async {
    await push.disable();
    expect(functions.calls.single,
        {'installationId': 'synthetic-installation-id'});
  });
}

class _Auth extends Fake implements FirebaseAuth {
  User? user = _User();
  @override
  User? get currentUser => user;
}

class _User extends Fake implements User {
  @override
  String get uid => 'student-1';
}

class _Settings extends Fake implements NotificationSettings {
  _Settings(this.authorizationStatus);
  @override
  final AuthorizationStatus authorizationStatus;
}

class _Messaging extends Fake implements FirebaseMessaging {
  AuthorizationStatus status = AuthorizationStatus.authorized;
  int permissionCalls = 0;
  int registrationCalls = 0;
  VoidCallback? onRegister;
  final registrations = StreamController<String>.broadcast();
  final unregistrations = StreamController<String>.broadcast();
  RemoteMessage? initialMessage;
  @override
  Future<String?> getAPNSToken() async => null;
  @override
  Future<NotificationSettings> requestPermission(
      {bool alert = true,
      bool announcement = false,
      bool badge = true,
      bool carPlay = false,
      bool criticalAlert = false,
      bool provisional = false,
      bool sound = true,
      bool providesAppNotificationSettings = false}) async {
    permissionCalls++;
    return _Settings(status);
  }

  @override
  Future<NotificationSettings> getNotificationSettings() async =>
      _Settings(status);
  @override
  Future<void> register(
      {String? vapidKey, String? serviceWorkerScriptPath}) async {
    registrationCalls++;
    onRegister?.call();
    registrations.add('synthetic-installation-id');
  }

  @override
  Stream<String> get onRegistered => registrations.stream;
  @override
  Stream<String> get onUnregistered => unregistrations.stream;
  @override
  Future<void> unregister() async =>
      unregistrations.add('synthetic-installation-id');

  @override
  Future<RemoteMessage?> getInitialMessage() async => initialMessage;
}

class _Functions extends Fake implements FirebaseFunctions {
  final calls = <dynamic>[];
  Object? failure;
  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable(this);
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.functions);
  final _Functions functions;
  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    if (functions.failure != null) throw functions.failure!;
    functions.calls.add(parameters);
    return _Result<T>();
  }
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {}
