import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_connection.dart';

class AdminNotification {
  const AdminNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.targetId,
    required this.isRead,
    this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final String targetId;
  final bool isRead;
  final DateTime? createdAt;
}

class MindCareAdminNotifications {
  MindCareAdminNotifications({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseConnection.firestore,
        _auth = auth ?? FirebaseConnection.auth;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  void _checkOwner(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw StateError(
          'This administrator session has changed. Sign in again.');
    }
  }

  Stream<List<AdminNotification>> watchNotifications(String uid) {
    _checkOwner(uid);
    return _firestore
        .collection('adminNotifications')
        .doc(uid)
        .collection('items')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snapshot) {
      final notifications = <AdminNotification>[];
      for (final document in snapshot.docs) {
        final data = document.data();
        final createdAt = data['createdAt'];
        notifications.add(AdminNotification(
          id: document.id,
          title: data['title'] as String,
          body: data['body'] as String,
          type: data['type'] as String,
          targetId: data['targetId'] as String,
          isRead: data['isRead'] == true,
          createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
        ));
      }
      return notifications;
    });
  }

  Stream<bool> watchPreference(String uid) {
    _checkOwner(uid);
    return _firestore
        .collection('adminPreferences')
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.hasPendingWrites)
        .map((snapshot) => snapshot.data()?['notificationsEnabled'] == true);
  }

  Future<void> setPreference(String uid, bool enabled) async {
    _checkOwner(uid);
    try {
      await _firestore.collection('adminPreferences').doc(uid).set({
        'notificationsEnabled': enabled,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      throw StateError(
          'Could not save notification preferences. Please retry.');
    }
  }

  Future<void> markRead(String uid, String notificationId) async {
    _checkOwner(uid);
    try {
      await _firestore
          .collection('adminNotifications')
          .doc(uid)
          .collection('items')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (_) {
      throw StateError(
          'Could not mark the notification as read. Please retry.');
    }
  }
}
