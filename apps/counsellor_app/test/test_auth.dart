import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

UserProfile counsellorProfile({
  String uid = 'counsellor-1',
  String role = 'counsellor',
  String status = 'active',
}) {
  return UserProfile(
    uid: uid,
    displayName: 'Test Counsellor',
    role: role,
    status: status,
    anonymousChat: true,
    notificationsEnabled: true,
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
  int signInCalls = 0;
  int signOutCalls = 0;
  String? submittedEmail;
  String? submittedPassword;
  String? submittedRole;
  bool emitUserBeforeSignInCompletes = false;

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
