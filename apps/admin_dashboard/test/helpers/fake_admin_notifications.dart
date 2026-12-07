import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_data/mindcare_data.dart';

class TestAdminNotifications extends Fake
    implements MindCareAdminNotifications {
  final items = <String, List<AdminNotification>>{};
  final preferences = <String, bool>{};
  final _itemChanges = <String, StreamController<List<AdminNotification>>>{};
  final _preferenceChanges = <String, StreamController<bool>>{};
  final watchedUids = <String>[];
  final watchedPreferenceUids = <String>[];
  final preferenceWrites = <({String uid, bool enabled})>[];
  final readWrites = <({String uid, String id})>[];
  Object? listError;
  Object? preferenceLoadError;
  Object? preferenceSaveError;
  Object? readError;
  Future<void>? pendingList;
  Future<void>? pendingPreferenceSave;
  Future<void>? pendingRead;
  bool autoEmitPreference = true;

  StreamController<List<AdminNotification>> _itemsFor(String uid) =>
      _itemChanges.putIfAbsent(
          uid, () => StreamController<List<AdminNotification>>.broadcast());

  StreamController<bool> _preferenceFor(String uid) => _preferenceChanges
      .putIfAbsent(uid, () => StreamController<bool>.broadcast());

  @override
  Stream<List<AdminNotification>> watchNotifications(String uid) async* {
    watchedUids.add(uid);
    if (pendingList != null) await pendingList;
    if (listError != null) throw listError!;
    yield items[uid] ?? [];
    yield* _itemsFor(uid).stream;
  }

  @override
  Stream<bool> watchPreference(String uid) async* {
    watchedPreferenceUids.add(uid);
    if (preferenceLoadError != null) throw preferenceLoadError!;
    yield preferences[uid] ?? false;
    yield* _preferenceFor(uid).stream;
  }

  @override
  Future<void> setPreference(String uid, bool enabled) async {
    preferenceWrites.add((uid: uid, enabled: enabled));
    if (pendingPreferenceSave != null) await pendingPreferenceSave;
    if (preferenceSaveError != null) throw preferenceSaveError!;
    preferences[uid] = enabled;
    if (autoEmitPreference) emitPreference(uid, enabled);
  }

  @override
  Future<void> markRead(String uid, String notificationId) async {
    readWrites.add((uid: uid, id: notificationId));
    if (pendingRead != null) await pendingRead;
    if (readError != null) throw readError!;
    final updated = <AdminNotification>[];
    for (final item in items[uid] ?? <AdminNotification>[]) {
      updated.add(AdminNotification(
        id: item.id,
        title: item.title,
        body: item.body,
        type: item.type,
        targetId: item.targetId,
        isRead: item.isRead || item.id == notificationId,
        createdAt: item.createdAt,
      ));
    }
    emitItems(uid, updated);
  }

  void emitItems(String uid, List<AdminNotification> value) {
    items[uid] = value;
    _itemsFor(uid).add(value);
  }

  void emitPreference(String uid, bool value) {
    preferences[uid] = value;
    _preferenceFor(uid).add(value);
  }

  Future<void> close() async {
    for (final controller in _itemChanges.values) {
      await controller.close();
    }
    for (final controller in _preferenceChanges.values) {
      await controller.close();
    }
  }
}

class TestAdminPush extends Fake implements MindCarePush {
  final openedIds = StreamController<String>.broadcast();
  final deviceIds = StreamController<String>.broadcast();
  PushSetupStatus status = PushSetupStatus.enabled;
  Object? enableError;
  Object? disableError;
  Object? refreshError;
  Future<void>? pendingEnable;
  Future<void>? pendingDisable;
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
  Future<String?> initialNotificationId() async =>
      pendingInitialId == null ? initialId : await pendingInitialId;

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
    if (pendingDisable != null) await pendingDisable;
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
