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
  test('admin devices use the separate registration permission check',
      () async {
    final adminPush = MindCarePush(
        auth: auth,
        messaging: messaging,
        functions: functions,
        useEmulators: false,
        adminAudience: true);
    expect(await adminPush.enable(), PushSetupStatus.enabled);
    expect(functions.names, ['registerAdminDevice']);
    await adminPush.registerRefreshedDevice('refreshed-admin-installation');
    expect(functions.names, ['registerAdminDevice', 'registerAdminDevice']);
    await adminPush.disable();
    expect(functions.names.last, 'unregisterDevice');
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
    for (final id in [
      '../private/path',
      'with space',
      'a?b',
      'a.b',
      '',
      'x' * 129,
    ]) {
      messaging.initialMessage = RemoteMessage(data: {'notificationId': id});
      expect(await push.initialNotificationId(), isNull);
    }
    messaging.initialMessage =
        const RemoteMessage(data: {'notificationId': 'update_1-valid'});
    expect(await push.initialNotificationId(), 'update_1-valid');
  });

  test('native demo opens stay empty without using Firebase Messaging',
      () async {
    final demo = MindCarePush(
        auth: auth,
        functions: functions,
        messaging: messaging,
        useEmulators: true);
    messaging.initialMessage =
        const RemoteMessage(data: {'notificationId': 'update-1'});
    expect(await demo.initialNotificationId(), isNull);
    expect(await demo.openedNotificationIds.toList(), isEmpty);
    expect(messaging.permissionCalls, 0);
    expect(messaging.registrationCalls, 0);
  });

  test(
      'unregistration captures the device ID before removing its owner binding',
      () async {
    await push.disable();
    expect(functions.calls.single,
        {'installationId': 'synthetic-installation-id'});
  });

  test('signed-out cleanup does not unregister the current SDK installation',
      () async {
    auth.user = null;
    await push.disable();
    expect(messaging.unregistrationCalls, 0);
    expect(functions.calls, isEmpty);
  });

  test(
      'late unregistration for account A cannot remove account B device binding',
      () async {
    messaging.unregistrationWait = Completer<void>();
    final disable = push.disable();
    await Future<void>.delayed(Duration.zero);
    expect(messaging.unregistrationCalls, 1);

    auth.user = _User('student-2');
    messaging.unregistrationWait!.complete();
    await disable;

    expect(functions.calls, isEmpty);
  });

  test(
      'a new account registration waits for the previous SDK unregistration across instances',
      () async {
    messaging.unregistrationWait = Completer<void>();
    final disable = push.disable();
    await Future<void>.delayed(Duration.zero);
    auth.user = _User('student-2');
    final nextAccount = MindCarePush(
        auth: auth,
        messaging: messaging,
        functions: functions,
        useEmulators: false);
    final enable = nextAccount.enable();
    await Future<void>.delayed(Duration.zero);
    expect(messaging.registrationCalls, 0);

    messaging.unregistrationWait!.complete();
    await disable;
    expect(await enable, PushSetupStatus.enabled);
    expect(messaging.registrationCalls, 1);
    expect(functions.names, ['registerDevice']);
  });

  test('a queued registration is skipped if its initiating account changes',
      () async {
    messaging.unregistrationWait = Completer<void>();
    final disable = push.disable();
    await Future<void>.delayed(Duration.zero);
    final enable = push.enable();
    await Future<void>.delayed(Duration.zero);
    auth.user = _User('student-2');
    messaging.unregistrationWait!.complete();

    await disable;
    expect(await enable, PushSetupStatus.inAppOnly);
    expect(messaging.registrationCalls, 0);
    expect(functions.calls, isEmpty);
  });
}

class _Auth extends Fake implements FirebaseAuth {
  User? user = _User();
  @override
  User? get currentUser => user;
}

class _User extends Fake implements User {
  _User([this.uid = 'student-1']);

  @override
  final String uid;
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
  int unregistrationCalls = 0;
  Completer<void>? unregistrationWait;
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
  Future<void> unregister() async {
    unregistrationCalls++;
    await unregistrationWait?.future;
    unregistrations.add('synthetic-installation-id');
  }

  @override
  Future<RemoteMessage?> getInitialMessage() async => initialMessage;
}

class _Functions extends Fake implements FirebaseFunctions {
  final calls = <dynamic>[];
  final names = <String>[];
  Object? failure;
  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable(this, name);
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.functions, this.name);
  final _Functions functions;
  final String name;
  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    if (functions.failure != null) throw functions.failure!;
    functions.names.add(name);
    functions.calls.add(parameters);
    return _Result<T>();
  }
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {}
