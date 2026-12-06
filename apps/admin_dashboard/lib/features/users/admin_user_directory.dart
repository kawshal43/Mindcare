import 'package:cloud_firestore/cloud_firestore.dart';

import '../../shared/admin_models.dart';

class AdminUserDirectory {
  const AdminUserDirectory(this.firestore);

  final FirebaseFirestore firestore;

  Future<List<AdminUser>> loadUsers() async {
    final snapshot = await firestore
        .collection('accountDirectory')
        .get(const GetOptions(source: Source.server));
    final accounts = <({AdminUser user, DateTime createdAt})>[];

    for (final document in snapshot.docs) {
      final data = document.data();
      final role = switch (data['role']) {
        'student' => AdminUserRole.student,
        'counsellor' => AdminUserRole.counsellor,
        _ => null,
      };
      final status = switch (data['status']) {
        'active' => AccountStatus.active,
        'disabled' => AccountStatus.disabled,
        _ => null,
      };
      final fullName = data['fullName'];
      final email = data['email'];
      final timestamp = data['createdAt'];
      if (role == null ||
          status == null ||
          fullName is! String ||
          fullName.trim().isEmpty ||
          email is! String ||
          email.trim().isEmpty ||
          timestamp is! Timestamp) {
        throw const FormatException('Invalid account directory record.');
      }

      final createdAt = timestamp.toDate();
      accounts.add((
        user: AdminUser(
          id: document.id,
          fullName: fullName.trim(),
          email: email.trim(),
          role: role,
          status: status,
          createdDateLabel: formatAdminDate(createdAt),
        ),
        createdAt: createdAt,
      ));
    }

    accounts
        .sort((first, second) => second.createdAt.compareTo(first.createdAt));
    return [for (final account in accounts) account.user];
  }
}
