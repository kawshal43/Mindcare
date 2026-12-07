import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

UserProfile counsellorProfile({
  String uid = 'counsellor-1',
  String role = 'counsellor',
  String status = 'active',
  bool isOnDuty = false,
  int workingStartMinutes = 540,
  int workingEndMinutes = 1020,
  String displayName = 'Test Counsellor',
  bool notificationsEnabled = true,
}) {
  return UserProfile(
    uid: uid,
    displayName: displayName,
    role: role,
    status: status,
    anonymousChat: true,
    notificationsEnabled: notificationsEnabled,
    isOnDuty: isOnDuty,
    workingStartMinutes: workingStartMinutes,
    workingEndMinutes: workingEndMinutes,
  );
}

class TestMindCareAuth extends Fake implements MindCareAuth {
  TestMindCareAuth({this.currentUid, this.profile});

  final _userIds = StreamController<String?>.broadcast();
  final _profiles = StreamController<UserProfile?>.broadcast();
  String? currentUid;
  UserProfile? profile;
  Object? signInError;
  Object? signOutError;
  Future<void>? pendingSignIn;
  Future<void>? pendingAvailability;
  Object? availabilityError;
  bool autoEmitAvailability = true;
  int availabilityCalls = 0;
  bool? submittedIsOnDuty;
  int? submittedStartMinutes;
  int? submittedEndMinutes;
  int signInCalls = 0;
  int signOutCalls = 0;
  String? submittedEmail;
  String? submittedPassword;
  String? submittedRole;
  bool emitUserBeforeSignInCompletes = false;
  Object? preferenceError;
  Future<void>? pendingPreference;
  final savedNotificationPreferences = <bool>[];
  Object? resetPasswordError;
  Future<void>? pendingPasswordReset;
  final resetEmails = <String>[];
  Object? displayNameError;
  Future<void>? pendingDisplayName;
  bool autoEmitDisplayName = true;
  final savedDisplayNames = <String>[];
  Object? passwordChangeError;
  Future<void>? pendingPasswordChange;
  final passwordChanges = <List<String>>[];

  @override
  Future<void> resetPassword(String email) async {
    resetEmails.add(email);
    if (pendingPasswordReset != null) await pendingPasswordReset;
    if (resetPasswordError != null) throw resetPasswordError!;
  }

  @override
  Future<void> changePassword(
      String currentPassword, String newPassword) async {
    passwordChanges.add([currentPassword, newPassword]);
    if (pendingPasswordChange != null) await pendingPasswordChange;
    if (passwordChangeError != null) throw passwordChangeError!;
  }

  @override
  Future<void> updateDisplayName(String value) async {
    final previous = profile;
    savedDisplayNames.add(value);
    if (pendingDisplayName != null) await pendingDisplayName;
    if (displayNameError != null) throw displayNameError!;
    if (autoEmitDisplayName && previous != null && currentUid == previous.uid) {
      updateProfile(UserProfile(
        uid: previous.uid,
        displayName: value,
        role: previous.role,
        status: previous.status,
        anonymousChat: previous.anonymousChat,
        notificationsEnabled: previous.notificationsEnabled,
        isOnDuty: previous.isOnDuty,
        workingStartMinutes: previous.workingStartMinutes,
        workingEndMinutes: previous.workingEndMinutes,
      ));
    }
  }

  @override
  Future<void> savePreferences(
      {required bool anonymousChat, required bool notificationsEnabled}) async {
    final previous = profile;
    savedNotificationPreferences.add(notificationsEnabled);
    if (pendingPreference != null) await pendingPreference;
    if (preferenceError != null) throw preferenceError!;
    if (previous != null && currentUid == previous.uid) {
      updateProfile(UserProfile(
        uid: previous.uid,
        displayName: previous.displayName,
        role: previous.role,
        status: previous.status,
        anonymousChat: anonymousChat,
        notificationsEnabled: notificationsEnabled,
        isOnDuty: previous.isOnDuty,
        workingStartMinutes: previous.workingStartMinutes,
        workingEndMinutes: previous.workingEndMinutes,
      ));
    }
  }

  @override
  Stream<String?> get userIds async* {
    yield currentUid;
    yield* _userIds.stream;
  }

  @override
  Stream<UserProfile?> watchProfile(String uid) async* {
    yield profile;
    yield* _profiles.stream;
  }

  @override
  Future<void> signIn(
    String email,
    String password, {
    required String role,
  }) async {
    signInCalls++;
    submittedEmail = email;
    submittedPassword = password;
    submittedRole = role;
    if (emitUserBeforeSignInCompletes) {
      currentUid = 'counsellor-1';
      _userIds.add(currentUid);
    }
    if (pendingSignIn != null) {
      await pendingSignIn;
    }
    if (signInError != null) {
      if (emitUserBeforeSignInCompletes) {
        currentUid = null;
        _userIds.add(null);
      }
      throw signInError!;
    }
    profile = counsellorProfile();
    currentUid = profile!.uid;
    _userIds.add(currentUid);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    if (signOutError != null) {
      throw signOutError!;
    }
    currentUid = null;
    _userIds.add(null);
  }

  @override
  Future<void> updateAvailability(
      {required bool isOnDuty,
      required int workingStartMinutes,
      required int workingEndMinutes}) async {
    availabilityCalls++;
    submittedIsOnDuty = isOnDuty;
    submittedStartMinutes = workingStartMinutes;
    submittedEndMinutes = workingEndMinutes;
    final previous = profile;
    if (pendingAvailability != null) await pendingAvailability;
    if (availabilityError != null) throw availabilityError!;
    if (autoEmitAvailability &&
        previous != null &&
        currentUid == previous.uid) {
      updateProfile(UserProfile(
        uid: previous.uid,
        displayName: previous.displayName,
        role: previous.role,
        status: previous.status,
        anonymousChat: previous.anonymousChat,
        notificationsEnabled: previous.notificationsEnabled,
        isOnDuty: isOnDuty,
        workingStartMinutes: workingStartMinutes,
        workingEndMinutes: workingEndMinutes,
      ));
    }
  }

  void updateProfile(UserProfile? value) {
    profile = value;
    _profiles.add(value);
  }

  void changeAccount(String uid, UserProfile value) {
    currentUid = uid;
    profile = value;
    _userIds.add(uid);
  }

  void sendProfileError() {
    _profiles.addError(StateError('Profile unavailable'));
  }

  Future<void> close() async {
    await _userIds.close();
    await _profiles.close();
  }
}
