import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_data/mindcare_data.dart';

class TestMindCarePush extends Fake implements MindCarePush {
  final openedIds = StreamController<String>.broadcast();
  final deviceIds = StreamController<String>.broadcast();
  PushSetupStatus status = PushSetupStatus.enabled;
  Object? enableError;
  Object? disableError;
  Object? refreshError;
  Future<void>? pendingEnable;
  Future<String?>? pendingInitialId;
  String? initialId;
  int enableCalls = 0;
  int disableCalls = 0;
  int refreshCalls = 0;
  final refreshedDeviceIds = <String>[];

  @override
  Stream<String> get openedNotificationIds => openedIds.stream;

  @override
  Stream<String> get registeredDeviceIds => deviceIds.stream;

  @override
  Future<String?> initialNotificationId() async {
    if (pendingInitialId != null) return pendingInitialId;
    return initialId;
  }

  @override
  Future<PushSetupStatus> enable() async {
    enableCalls++;
    if (pendingEnable != null) await pendingEnable;
    if (enableError != null) throw enableError!;
    return status;
  }

  @override
  Future<void> disable() async {
    disableCalls++;
    if (disableError != null) throw disableError!;
  }

  @override
  Future<void> refreshRegistration() async {
    refreshCalls++;
    if (refreshError != null) throw refreshError!;
  }

  @override
  Future<void> registerRefreshedDevice(String installationId) async {
    refreshedDeviceIds.add(installationId);
    if (refreshError != null) throw refreshError!;
  }

  Future<void> close() async {
    await openedIds.close();
    await deviceIds.close();
  }
}
