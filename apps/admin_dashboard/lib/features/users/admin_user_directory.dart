import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mindcare_core/mindcare_core.dart';

import '../../shared/admin_models.dart';

class AdminUserDirectory {
  const AdminUserDirectory(this.firestore);

  final FirebaseFirestore firestore;

  CollectionReference<Map<String, dynamic>> get _resources =>
      firestore.collection('supportResources');

  /// Watches drafts and published resources, most recently updated first.
  ///
  /// Waits for Firestore's update timestamp before showing a new write.
  Stream<List<SupportResource>> watchResources() {
    return _resources.orderBy('updatedAt', descending: true).snapshots().map(
      (snapshot) {
        final resources = <SupportResource>[];
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final updatedAt = data['updatedAt'];
          if (updatedAt is! Timestamp) continue;
          final resource = SupportResourceData.fromMap(data);
          resources.add(SupportResource(
            id: doc.id,
            title: resource.title,
            description: resource.description,
            category: resource.category,
            link: resource.link,
            published: resource.published,
            updatedDateLabel: formatAdminDate(updatedAt.toDate()),
          ));
        }
        return resources;
      },
    );
  }

  /// Creates a document for an empty ID or saves changes to the existing ID.
  ///
  /// The admin claim is checked by Firestore rules on every write.
  Future<void> saveResource(SupportResource resource) {
    final doc =
        resource.id.isEmpty ? _resources.doc() : _resources.doc(resource.id);
    final data = SupportResourceData(
      title: resource.title,
      description: resource.description,
      category: resource.category,
      link: resource.link,
      published: resource.published,
    );
    return doc.set({
      ...data.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Removes the stored resource by its Firestore document ID.
  Future<void> deleteResource(SupportResource resource) =>
      _resources.doc(resource.id).delete();

  Stream<List<ActivityItem>> watchActivity() {
    return firestore
        .collection('accountActivity')
        .orderBy('createdAt', descending: true)
        .limit(15)
        .snapshots()
        .map((snapshot) => [
              for (final document in snapshot.docs)
                _readActivity(document.data()),
            ]);
  }

  ActivityItem _readActivity(Map<String, dynamic> data) {
    final (title, type) = switch (data['action']) {
      'counsellorCreated' => (
          'Counsellor account set up',
          ActivityType.counsellorCreated
        ),
      'accountEnabled' => ('Account enabled', ActivityType.statusChanged),
      'accountDisabled' => ('Account disabled', ActivityType.accountDisabled),
      _ => throw const FormatException('Invalid account activity action.'),
    };
    final date = (data['createdAt'] as Timestamp).toDate();
    final actor = data['actorUid'] as String;
    final account = data['accountUid'] as String;
    return ActivityItem(
      title: title,
      description: 'Account ID $account',
      timeAndActor: '${formatAdminDate(date)} • Admin ID $actor',
      type: type,
    );
  }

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
