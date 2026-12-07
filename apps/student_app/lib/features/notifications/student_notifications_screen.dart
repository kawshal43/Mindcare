import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import 'student_notification_text.dart';

class StudentNotificationsScreen extends StatefulWidget {
  const StudentNotificationsScreen(
      {super.key,
      required this.messaging,
      required this.studentId,
      required this.onOpen});

  final MindCareMessaging messaging;
  final String studentId;
  final Future<void> Function(BuildContext context, String notificationId)
      onOpen;

  @override
  State<StudentNotificationsScreen> createState() =>
      _StudentNotificationsScreenState();
}

class _StudentNotificationsScreenState
    extends State<StudentNotificationsScreen> {
  late Stream<List<AppNotification>> _notifications =
      widget.messaging.watchNotifications(widget.studentId);
  String? _openingId;
  String? _error;

  @override
  void didUpdateWidget(covariant StudentNotificationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentId != widget.studentId ||
        oldWidget.messaging != widget.messaging) {
      _notifications = widget.messaging.watchNotifications(widget.studentId);
      _openingId = null;
      _error = null;
    }
  }

  Future<void> _open(String notificationId) async {
    if (_openingId != null) return;
    final studentId = widget.studentId;
    setState(() {
      _openingId = notificationId;
      _error = null;
    });
    try {
      await widget.onOpen(context, notificationId);
    } catch (error) {
      if (mounted && widget.studentId == studentId) {
        setState(() => _error = error is StateError
            ? error.message.toString()
            : 'Unable to open this update. Please retry.');
      }
    } finally {
      if (mounted && widget.studentId == studentId) {
        setState(() => _openingId = null);
      }
    }
  }

  String _timeLabel(DateTime instant) {
    final campus = toCampusTime(instant);
    final hour = campus.hour.toString().padLeft(2, '0');
    final minute = campus.minute.toString().padLeft(2, '0');
    return '${campus.day}/${campus.month}/${campus.year} $hour:$minute (Sri Lanka)';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      appBar: AppBar(title: const Text('Notifications')),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: StreamBuilder<List<AppNotification>>(
          stream: _notifications,
          builder: (context, snapshot) {
            final notifications = <AppNotification>[];
            for (final notification in snapshot.data ?? <AppNotification>[]) {
              if (isStudentNotification(notification)) {
                notifications.add(notification);
              }
            }
            return ListView(padding: const EdgeInsets.all(20), children: [
              const Text(
                  'Open an update to view its conversation or session. Device delivery is separate from reading or counsellor review.'),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Semantics(
                    liveRegion: true,
                    child: Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error))),
              ],
              const SizedBox(height: 16),
              if (snapshot.hasError) ...[
                const Text('Unable to load your notifications. Please retry.'),
                TextButton(
                    onPressed: () => setState(() => _notifications =
                        widget.messaging.watchNotifications(widget.studentId)),
                    child: const Text('Retry notifications')),
              ] else if (snapshot.connectionState == ConnectionState.waiting)
                const Center(child: CircularProgressIndicator())
              else if (notifications.isEmpty)
                const Text('No notifications yet.')
              else
                for (final notification in notifications)
                  Card(
                      color: Colors.white,
                      child: ListTile(
                        key: ValueKey(notification.id),
                        title: Text(studentNotificationTitle(notification)),
                        subtitle: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                      'Open to view a private support update.'),
                                  const SizedBox(height: 6),
                                  Text(notification.isRead ? 'Read' : 'Unread'),
                                  const SizedBox(height: 6),
                                  Text(studentPushStatus(
                                      notification.pushStatus)),
                                  if (notification.createdAt != null) ...[
                                    const SizedBox(height: 6),
                                    Text(_timeLabel(notification.createdAt!)),
                                  ],
                                  if (_openingId == notification.id)
                                    const Text('Opening...'),
                                ])),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openingId != null
                            ? null
                            : () => _open(notification.id),
                      )),
            ]);
          },
        ),
      ))),
    );
  }
}
