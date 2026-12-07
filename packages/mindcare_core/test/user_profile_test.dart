import 'package:mindcare_core/mindcare_core.dart';
import 'package:test/test.dart';

void main() {
  Map<String, dynamic> studentProfile() {
    return {
      'displayName': 'Demo Student',
      'role': 'student',
      'status': 'active',
      'anonymousChat': true,
      'notificationsEnabled': false,
    };
  }

  test('reads identity, role and explicit preferences', () {
    final profile = UserProfile.fromMap('student-1', studentProfile());
    expect(profile.uid, 'student-1');
    expect(profile.role, 'student');
    expect(profile.isActive, isTrue);
    expect(profile.anonymousChat, isTrue);
    expect(profile.notificationsEnabled, isFalse);
  });

  test('disabled profiles never count as active', () {
    final data = studentProfile();
    data['status'] = 'disabled';
    expect(UserProfile.fromMap('student-1', data).isActive, isFalse);
  });

  test('rejects unknown roles and status values', () {
    for (final field in ['role', 'status']) {
      final data = studentProfile();
      data[field] = 'unknown';
      expect(
          () => UserProfile.fromMap('student-1', data), throwsFormatException);
    }
  });

  test('rejects missing identity and malformed preferences', () {
    expect(
        () => UserProfile.fromMap('', studentProfile()), throwsFormatException);
    for (final field in [
      'displayName',
      'anonymousChat',
      'notificationsEnabled'
    ]) {
      final data = studentProfile();
      data.remove(field);
      expect(
          () => UserProfile.fromMap('student-1', data), throwsFormatException);
    }
  });

  test('rejects malformed availability rather than guessing working hours', () {
    final invalidValues = [
      {'isOnDuty': 'yes'},
      {'workingStartMinutes': -1},
      {'workingEndMinutes': 1441},
      {'workingStartMinutes': 1100, 'workingEndMinutes': 1000},
      {'workingStartMinutes': '09:00'},
    ];
    for (final changes in invalidValues) {
      final data = studentProfile();
      data.addAll(changes);
      expect(
          () => UserProfile.fromMap('student-1', data), throwsFormatException);
    }
  });
}
