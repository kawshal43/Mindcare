import 'package:flutter/material.dart';
import 'package:mindcare_data/mindcare_data.dart';
import '../auth/admin_auth.dart';

class AdminNotificationsDialog extends StatefulWidget {
  const AdminNotificationsDialog(
      {super.key,
      required this.service,
      required this.uid,
      required this.auth});

  final MindCareAdminNotifications service;
  final String uid;
  final AdminAuth auth;

  @override
  State<AdminNotificationsDialog> createState() =>
      _AdminNotificationsDialogState();
}

class _AdminNotificationsDialogState extends State<AdminNotificationsDialog> {
  late Stream<List<AdminNotification>> _notifications =
      widget.service.watchNotifications(widget.uid);
  bool _opening = false;
  String? _error;
  int _accountVersion = 0;

  @override
  void didUpdateWidget(covariant AdminNotificationsDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.service != widget.service ||
        oldWidget.auth != widget.auth) {
      _accountVersion++;
      _notifications = widget.service.watchNotifications(widget.uid);
      _opening = false;
      _error = null;
    }
  }

  bool _sameAccount(String uid, int version) {
    return mounted &&
        widget.uid == uid &&
        widget.auth.currentUid == uid &&
        version == _accountVersion;
  }

  Future<void> _open(AdminNotification notification) async {
    if (_opening) return;
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(notification.id) ||
        (notification.type != 'account' && notification.type != 'resource')) {
      return;
    }
    final uid = widget.uid;
    final service = widget.service;
    final version = _accountVersion;
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      await widget.auth.refreshAccount(expectedUid: uid);
      if (!_sameAccount(uid, version)) return;
      await service.markRead(uid, notification.id);
      if (mounted && _sameAccount(uid, version)) {
        Navigator.of(context).pop(notification);
      }
    } catch (_) {
      if (_sameAccount(uid, version)) {
        setState(() => _error = 'Could not open this update. Please retry.');
      }
    } finally {
      if (_sameAccount(uid, version)) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Admin notifications'),
      scrollable: true,
      content: SizedBox(
        width: 480,
        child: StreamBuilder<List<AdminNotification>>(
          stream: _notifications,
          builder: (context, snapshot) {
            final notifications = <AdminNotification>[];
            for (final notification in snapshot.data ?? <AdminNotification>[]) {
              if (notification.type == 'account' ||
                  notification.type == 'resource') {
                notifications.add(notification);
              }
            }
            return Column(mainAxisSize: MainAxisSize.min, children: [
              const Text(
                  'Account and resource updates. Device delivery is separate from reading an update.'),
              const SizedBox(height: 8),
              const Text('Latest 100 updates'),
              const SizedBox(height: 16),
              if (_error != null) Text(_error!),
              if (snapshot.hasError) ...[
                const Text('Could not load notifications.'),
                TextButton(
                    onPressed: () => setState(() => _notifications =
                        widget.service.watchNotifications(widget.uid)),
                    child: const Text('Retry notifications')),
              ] else if (snapshot.connectionState == ConnectionState.waiting)
                const Text('Loading notifications...')
              else if (notifications.isEmpty)
                const Text('No notifications yet.')
              else
                for (final notification in notifications)
                  ListTile(
                    key: ValueKey(notification.id),
                    enabled: !_opening,
                    title: Text(notification.type == 'resource'
                        ? 'Resource update'
                        : 'Account update'),
                    subtitle:
                        const Text('Open to view the current management list.'),
                    trailing: Icon(notification.isRead
                        ? Icons.mark_email_read_outlined
                        : Icons.mark_email_unread_outlined),
                    onTap: () => _open(notification),
                  ),
            ]);
          },
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close notifications'))
      ],
    );
  }
}
