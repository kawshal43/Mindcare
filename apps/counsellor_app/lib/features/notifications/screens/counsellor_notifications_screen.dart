import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../../../app/theme.dart';
import '../../../shared/session_format.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/responsive_page.dart';
import '../counsellor_notification_text.dart';

class CounsellorNotificationsScreen extends StatefulWidget {
  const CounsellorNotificationsScreen({
    super.key,
    required this.profile,
    required this.messaging,
    required this.auth,
    required this.push,
    required this.onOpen,
    required this.onBack,
    required this.onRetry,
  });

  final UserProfile profile;
  final MindCareMessaging? messaging;
  final MindCareAuth? auth;
  final MindCarePush? push;
  final Future<void> Function(String id) onOpen;
  final VoidCallback onBack;
  final VoidCallback onRetry;

  @override
  State<CounsellorNotificationsScreen> createState() =>
      _CounsellorNotificationsScreenState();
}

class _CounsellorNotificationsScreenState
    extends State<CounsellorNotificationsScreen> {
  Stream<List<AppNotification>>? _notifications;
  String? _openingId;
  String? _openError;
  String? _preferenceMessage;
  bool _savingPreference = false;
  bool _disablePending = false;
  int _accountVersion = 0;

  @override
  void initState() {
    super.initState();
    _watchNotifications();
  }

  void _watchNotifications() {
    _notifications = widget.messaging?.watchNotifications(widget.profile.uid);
  }

  @override
  void didUpdateWidget(covariant CounsellorNotificationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.uid != widget.profile.uid ||
        oldWidget.messaging != widget.messaging ||
        oldWidget.auth != widget.auth ||
        oldWidget.push != widget.push) {
      _accountVersion++;
      _openingId = null;
      _openError = null;
      _preferenceMessage = null;
      _savingPreference = false;
      _disablePending = false;
      _watchNotifications();
    }
  }

  bool _sameAccount(String uid, int version) {
    return mounted &&
        widget.profile.uid == uid &&
        version == _accountVersion &&
        widget.profile.isActive &&
        widget.profile.role == 'counsellor';
  }

  Future<void> _open(String id) async {
    if (_openingId != null) return;
    final uid = widget.profile.uid;
    final version = _accountVersion;
    setState(() {
      _openingId = id;
      _openError = null;
    });
    try {
      await widget.onOpen(id);
    } catch (_) {
      if (_sameAccount(uid, version)) {
        setState(() => _openError =
            'Unable to open this update. Please retry from this list.');
      }
    } finally {
      if (_sameAccount(uid, version)) setState(() => _openingId = null);
    }
  }

  Future<void> _setDeviceNotifications(bool enable) async {
    final auth = widget.auth;
    if (_savingPreference || auth == null) return;
    final uid = widget.profile.uid;
    final version = _accountVersion;
    final anonymousChat = widget.profile.anonymousChat;
    setState(() {
      _savingPreference = true;
      _preferenceMessage = null;
    });
    try {
      PushSetupStatus? status;
      if (enable) {
        final push = widget.push;
        if (push == null) {
          status = PushSetupStatus.inAppOnly;
        } else {
          status = await push.enable();
          if (!_sameAccount(uid, version)) return;
        }
      }
      final enabled = enable && status == PushSetupStatus.enabled;
      await auth.savePreferences(
          anonymousChat: anonymousChat, notificationsEnabled: enabled);
      if (!_sameAccount(uid, version)) return;
      if (!enable) {
        _disablePending = true;
        await widget.push?.disable();
        if (!_sameAccount(uid, version)) return;
        _disablePending = false;
      }
      setState(() {
        if (!enable) {
          _preferenceMessage =
              'Device notifications are off. In-app updates remain available.';
        } else if (status == PushSetupStatus.enabled) {
          _preferenceMessage =
              'Device notifications enabled. Delivery can still be delayed.';
        } else if (status == PushSetupStatus.permissionDenied) {
          _preferenceMessage =
              'Permission was not granted. In-app updates remain available.';
        } else {
          _preferenceMessage =
              'Device notifications are unavailable on this device or build. In-app updates remain available.';
        }
      });
    } catch (_) {
      if (_sameAccount(uid, version)) {
        setState(() => _preferenceMessage =
            'Could not finish the device notification change. Please retry.');
      }
    } finally {
      if (_sameAccount(uid, version)) {
        setState(() => _savingPreference = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsivePage(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextButton.icon(
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back),
          label: const Text('Back to home'),
        ),
        const SizedBox(height: 12),
        const PageHeader(
          label: 'PRIVATE UPDATES',
          title: 'Notifications',
          subtitle:
              'Open an update to view its conversation, alert or session.',
        ),
        const SizedBox(height: 20),
        const NoticeBanner(
          title: 'Human review is separate',
          subtitle:
              'Reading an update does not acknowledge or review an alert. Device delivery can be delayed.',
        ),
        const SizedBox(height: 20),
        Text(widget.profile.notificationsEnabled
            ? 'Device notifications: on'
            : 'Device notifications: off'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: _savingPreference || widget.auth == null
                ? null
                : () => _setDeviceNotifications(true),
            icon: const Icon(Icons.notifications_active_outlined),
            label: const Text('Enable device notifications'),
          ),
          if (widget.profile.notificationsEnabled || _disablePending)
            TextButton(
              onPressed: _savingPreference || widget.auth == null
                  ? null
                  : () => _setDeviceNotifications(false),
              child: Text(_disablePending
                  ? 'Retry turning off on this device'
                  : 'Turn off device notifications'),
            ),
        ]),
        if (_savingPreference) const Text('Saving notification preference...'),
        const SizedBox(height: 8),
        Text(_preferenceMessage ??
            'Permission is requested only when you enable device notifications. Private updates stay available in this list.'),
        if (_openError != null) ...[
          const SizedBox(height: 16),
          Text(_openError!, style: const TextStyle(color: AppColors.errorRed)),
        ],
        const SizedBox(height: 20),
        StreamBuilder<List<AppNotification>>(
          stream: _notifications,
          builder: (context, snapshot) {
            if (widget.messaging == null || snapshot.hasError) {
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                        'Could not load your notifications. Please retry.'),
                    TextButton(
                        onPressed: () {
                          widget.onRetry();
                          setState(_watchNotifications);
                        },
                        child: const Text('Retry notifications')),
                  ]);
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final notifications = <AppNotification>[];
            for (final notification in snapshot.data ?? <AppNotification>[]) {
              if (isCounsellorNotification(notification)) {
                notifications.add(notification);
              }
            }
            if (notifications.isEmpty) {
              return const Text('No notifications yet.');
            }
            return Column(children: [
              for (final notification in notifications)
                Card(
                  child: ListTile(
                    key: ValueKey(notification.id),
                    title: Text(counsellorNotificationTitle(notification)),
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
                            Text(counsellorPushStatus(notification.pushStatus)),
                            if (notification.createdAt != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                  '${formatSessionStart(notification.createdAt!)} (Sri Lanka)'),
                            ],
                            if (_openingId == notification.id)
                              const Text('Opening...'),
                          ]),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openingId == null
                        ? () => _open(notification.id)
                        : null,
                  ),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
