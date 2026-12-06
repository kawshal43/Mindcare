/// Navigation sections available in the MindCare Admin sidebar.
enum AdminSection {
  dashboard,
  viewUsers,
  addCounsellor,
  supportResources,
  systemSettings,
}

/// Roles visible in the Admin User Management views.
enum AdminUserRole {
  student,
  counsellor,
}

/// Account access status controlled by administrators.
enum AccountStatus {
  active,
  disabled,
}

/// Basic account record shown in admin screens.
/// Private chats, mood logs, and passwords are never stored here.
class AdminUser {
  const AdminUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.status,
    required this.createdDateLabel,
  });

  final String id;
  final String fullName;
  final String email;
  final AdminUserRole role;
  final AccountStatus status;
  final String createdDateLabel;

  String get roleLabel {
    if (role == AdminUserRole.counsellor) {
      return 'Counsellor';
    }
    return 'Student';
  }

  bool get isActive => status == AccountStatus.active;

  AdminUser copyWith({
    AccountStatus? status,
  }) {
    return AdminUser(
      id: id,
      fullName: fullName,
      email: email,
      role: role,
      status: status ?? this.status,
      createdDateLabel: createdDateLabel,
    );
  }
}

/// Mental health support resource managed by administrators.
class SupportResource {
  const SupportResource({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.updatedDateLabel,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String updatedDateLabel;

  SupportResource copyWith({
    String? title,
    String? description,
    String? category,
    String? updatedDateLabel,
  }) {
    return SupportResource(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      updatedDateLabel: updatedDateLabel ?? this.updatedDateLabel,
    );
  }
}

/// Activity feed item shown on the right panel of the Admin Dashboard.
enum ActivityType {
  counsellorCreated,
  resourceUpdated,
  statusChanged,
  accountDisabled,
}

class ActivityItem {
  const ActivityItem({
    required this.title,
    required this.description,
    required this.timeAndActor,
    required this.type,
  });

  final String title;
  final String description;
  final String timeAndActor;
  final ActivityType type;
}

/// Synthetic mock records used while backend integration is pending.
class AdminMockData {
  // Base counts represent records outside the sample table rows so KPI totals
  // start at the values shown in the MindCare Figma design and still update
  // when counsellors or resources are added, edited, or deleted.
  static const String defaultAdminName = 'Alex Perera';
  static const String demoAdminEmail = 'admin@mindcare.edu';
  // Synthetic mock password for frontend TC03 demo only; replace with Firebase Auth.
  static const String demoAdminPassword = 'admin123';

  static const int extraStudentCount = 1246;
  static const int extraActiveStudentCount = 1236;
  static const int extraCounsellorCount = 20;
  static const int extraActiveCounsellorCount = 15;
  static const int extraResourceCount = 13;
  static const int extraPublishedResourceCount = 11;

  static const List<String> resourceCategories = [
    'Stress Management',
    'Anxiety & Panic',
    'Campus Wellbeing',
    'Crisis Helplines',
    'Mindfulness & Sleep',
  ];

  static List<AdminUser> initialUsers() {
    return const [
      AdminUser(
        id: 'c-101',
        fullName: 'Dr. Maya Silva',
        email: 'maya.silva@mindcare.edu',
        role: AdminUserRole.counsellor,
        status: AccountStatus.active,
        createdDateLabel: '02 Dec 2026',
      ),
      AdminUser(
        id: 'c-102',
        fullName: 'Daniel Fernando',
        email: 'daniel.f@mindcare.edu',
        role: AdminUserRole.counsellor,
        status: AccountStatus.active,
        createdDateLabel: '01 Dec 2026',
      ),
      AdminUser(
        id: 'c-103',
        fullName: 'Amara Okafor',
        email: 'amara.o@mindcare.edu',
        role: AdminUserRole.counsellor,
        status: AccountStatus.active,
        createdDateLabel: '30 Nov 2026',
      ),
      AdminUser(
        id: 's-201',
        fullName: 'K. Fernando',
        email: 'k.fernando@example.edu',
        role: AdminUserRole.student,
        status: AccountStatus.active,
        createdDateLabel: '28 Nov 2026',
      ),
      AdminUser(
        id: 'c-104',
        fullName: 'Dr. N. Perera',
        email: 'n.perera@example.edu',
        role: AdminUserRole.counsellor,
        status: AccountStatus.active,
        createdDateLabel: '25 Nov 2026',
      ),
      AdminUser(
        id: 's-202',
        fullName: 'R. Jayasinghe',
        email: 'r.jayasinghe@example.edu',
        role: AdminUserRole.student,
        status: AccountStatus.disabled,
        createdDateLabel: '22 Nov 2026',
      ),
    ];
  }

  static List<ActivityItem> initialActivities() {
    return const [
      ActivityItem(
        title: 'Counsellor account created',
        description: 'Dr. Maya Silva was added to your care team.',
        timeAndActor: '10:42 AM • Alex Perera',
        type: ActivityType.counsellorCreated,
      ),
      ActivityItem(
        title: 'Support resource updated',
        description: 'Campus Wellbeing Centre contact details were updated.',
        timeAndActor: '10:15 AM • Alex Perera',
        type: ActivityType.resourceUpdated,
      ),
      ActivityItem(
        title: 'Account status changed',
        description: 'Student account ST-1048 was enabled.',
        timeAndActor: '9:50 AM • Alex Perera',
        type: ActivityType.statusChanged,
      ),
      ActivityItem(
        title: 'Counsellor account disabled',
        description: 'Daniel Jay was disabled. Access has been revoked.',
        timeAndActor: '9:12 AM • Alex Perera',
        type: ActivityType.accountDisabled,
      ),
    ];
  }

  static List<SupportResource> initialResources() {
    return const [
      SupportResource(
        id: 'r-101',
        title: 'Managing Exam Stress',
        description:
            'Practical study pacing, break schedules, and breathing exercises for exam periods.',
        category: 'Stress Management',
        updatedDateLabel: '02 Dec 2026',
      ),
      SupportResource(
        id: 'r-102',
        title: 'Campus Wellbeing Centre Contacts',
        description:
            'Walk-in counselling hours, campus office location, and booking instructions.',
        category: 'Campus Wellbeing',
        updatedDateLabel: '01 Dec 2026',
      ),
      SupportResource(
        id: 'r-103',
        title: '5-4-3-2-1 Grounding Technique',
        description:
            'Step-by-step sensory grounding exercise for sudden anxiety or overwhelm.',
        category: 'Anxiety & Panic',
        updatedDateLabel: '29 Nov 2026',
      ),
      SupportResource(
        id: 'r-104',
        title: '24/7 Mental Health Emergency Helplines',
        description:
            'National crisis hotline numbers and after-hours emergency contact details.',
        category: 'Crisis Helplines',
        updatedDateLabel: '27 Nov 2026',
      ),
      SupportResource(
        id: 'r-105',
        title: 'Healthy Sleep Habits for Students',
        description:
            'Simple evening wind-down routines to improve rest during busy semesters.',
        category: 'Mindfulness & Sleep',
        updatedDateLabel: '24 Nov 2026',
      ),
    ];
  }
}

/// Formats a date as "06 Dec 2026" using built-in Dart without extra packages.
String formatAdminDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final day = date.day.toString().padLeft(2, '0');
  final month = months[date.month - 1];
  return '$day $month ${date.year}';
}

/// Formats today's heading as "TODAY • 6 DECEMBER".
String formatTodayHeader(DateTime date) {
  const months = [
    'JANUARY',
    'FEBRUARY',
    'MARCH',
    'APRIL',
    'MAY',
    'JUNE',
    'JULY',
    'AUGUST',
    'SEPTEMBER',
    'OCTOBER',
    'NOVEMBER',
    'DECEMBER',
  ];
  return 'TODAY • ${date.day} ${months[date.month - 1]}';
}
