class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.role,
    required this.status,
    required this.anonymousChat,
    required this.notificationsEnabled,
    this.isOnDuty = false,
    this.workingStartMinutes = 540,
    this.workingEndMinutes = 1020,
  });

  final String uid;
  final String displayName;
  final String role;
  final String status;
  final bool anonymousChat;
  final bool notificationsEnabled;
  final bool isOnDuty;
  final int workingStartMinutes;
  final int workingEndMinutes;

  bool get isActive => status == 'active';

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    final role = data['role'];
    final status = data['status'];
    final isOnDuty = data['isOnDuty'] ?? false;
    final workingStartMinutes = data['workingStartMinutes'] ?? 540;
    final workingEndMinutes = data['workingEndMinutes'] ?? 1020;
    if (uid.isEmpty ||
        data['displayName'] is! String ||
        (role != 'student' && role != 'counsellor') ||
        (status != 'active' && status != 'disabled') ||
        data['anonymousChat'] is! bool ||
        data['notificationsEnabled'] is! bool ||
        isOnDuty is! bool ||
        workingStartMinutes is! int ||
        workingEndMinutes is! int ||
        workingStartMinutes < 0 ||
        workingEndMinutes > 1440 ||
        workingStartMinutes >= workingEndMinutes) {
      throw const FormatException('The account profile is incomplete.');
    }
    return UserProfile(
      uid: uid,
      displayName: data['displayName'] as String,
      role: role as String,
      status: status as String,
      anonymousChat: data['anonymousChat'] as bool,
      notificationsEnabled: data['notificationsEnabled'] as bool,
      isOnDuty: isOnDuty,
      workingStartMinutes: workingStartMinutes,
      workingEndMinutes: workingEndMinutes,
    );
  }
}
