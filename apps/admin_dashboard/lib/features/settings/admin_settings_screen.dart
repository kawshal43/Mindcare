import 'package:flutter/material.dart';
import 'package:mindcare_data/mindcare_data.dart';
import '../auth/admin_auth.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({
    super.key,
    required this.uid,
    required this.auth,
    required this.onOpenAccount,
    required this.useEmulators,
    required this.projectId,
    this.notifications,
    this.push,
    this.onRetryPreference,
  });

  final String uid;
  final AdminAuth auth;
  final VoidCallback onOpenAccount;
  final bool useEmulators;
  final String projectId;
  final MindCareAdminNotifications? notifications;
  final MindCarePush? push;
  final VoidCallback? onRetryPreference;

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  late Stream<bool>? _preference = _watchPreference();
  bool _saving = false;
  bool? _waitingFor;
  String? _message;
  String? _error;
  bool? _lastRequested;
  int _accountVersion = 0;

  @override
  void didUpdateWidget(covariant AdminSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid ||
        oldWidget.notifications != widget.notifications ||
        oldWidget.push != widget.push ||
        oldWidget.auth != widget.auth) {
      _accountVersion++;
      _preference = _watchPreference();
      _saving = false;
      _waitingFor = null;
      _lastRequested = null;
      _message = null;
      _error = null;
    }
  }

  bool _sameAccount(String uid, int version) {
    return mounted &&
        widget.uid == uid &&
        widget.auth.currentUid == uid &&
        version == _accountVersion;
  }

  Stream<bool>? _watchPreference() {
    final uid = widget.uid;
    final version = _accountVersion;
    return widget.notifications?.watchPreference(uid).map((enabled) {
      if (_sameAccount(uid, version)) {
        if (_waitingFor == enabled) {
          _waitingFor = null;
        } else if (_waitingFor == null && _lastRequested != enabled) {
          _message = null;
        }
      }
      return enabled;
    });
  }

  Future<void> _setPreference(bool enabled) async {
    final service = widget.notifications;
    if (service == null || _saving) return;
    final uid = widget.uid;
    final version = _accountVersion;
    final auth = widget.auth;
    final push = widget.push;
    setState(() {
      _saving = true;
      _message = null;
      _error = null;
      _waitingFor = enabled;
      _lastRequested = enabled;
    });
    try {
      PushSetupStatus? status;
      await auth.refreshAccount(expectedUid: uid);
      if (!_sameAccount(uid, version)) return;
      if (enabled) status = await push?.enable();
      if (!_sameAccount(uid, version)) return;
      await auth.refreshAccount(expectedUid: uid);
      if (!_sameAccount(uid, version)) return;
      await service.setPreference(uid, enabled);
      if (!_sameAccount(uid, version)) return;
      if (!enabled) await push?.disable();
      if (!_sameAccount(uid, version)) return;
      setState(() {
        if (!enabled) {
          _message =
              'Device notifications disabled. In-app updates remain available.';
        } else if (status == PushSetupStatus.enabled) {
          _message =
              'Device registered. Delivery depends on browser permission and server configuration.';
        } else if (status == PushSetupStatus.permissionDenied) {
          _message =
              'Preference saved. Browser permission is denied; use in-app notifications.';
        } else {
          _message =
              'Preference saved. Device delivery is unavailable here; use in-app notifications.';
        }
      });
    } catch (_) {
      if (_sameAccount(uid, version)) {
        setState(() {
          _waitingFor = null;
          _error =
              'Could not complete notification setup. Check the saved preference and retry.';
        });
      }
    } finally {
      if (_sameAccount(uid, version)) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('System Settings',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          FilledButton.tonal(
              onPressed: widget.onOpenAccount,
              child: const Text('Manage my account')),
          const SizedBox(height: 24),
          const Text('Notifications',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const Text(
              'In-app account and resource updates remain available when device notifications are off.'),
          if (_preference == null)
            const Text('Notification preferences are unavailable.')
          else
            StreamBuilder<bool>(
              stream: _preference,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Could not load your saved preference.'),
                        TextButton(
                            onPressed: () => setState(() {
                                  _waitingFor = null;
                                  widget.onRetryPreference?.call();
                                  _preference = _watchPreference();
                                }),
                            child: const Text('Retry preference')),
                      ]);
                }
                if (!snapshot.hasData) {
                  return const Text('Loading saved preference...');
                }
                final waiting =
                    _waitingFor != null && snapshot.data != _waitingFor;
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Device notification preference'),
                        value: snapshot.data!,
                        onChanged: _saving || waiting
                            ? null
                            : (enabled) {
                                _waitingFor = null;
                                _setPreference(enabled);
                              },
                      ),
                      if (_saving || waiting)
                        const Text('Waiting for the saved preference...'),
                      if (_error != null) ...[
                        Text(_error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                        TextButton(
                          onPressed:
                              _saving || waiting || _lastRequested == null
                                  ? null
                                  : () => _setPreference(_lastRequested!),
                          child: const Text('Retry notification setup'),
                        ),
                      ],
                      if (_message != null && !waiting) Text(_message!),
                    ]);
              },
            ),
          const Divider(height: 40),
          const Text('Environment',
              style: TextStyle(fontWeight: FontWeight.w600)),
          Text(widget.useEmulators
              ? 'Local demonstration · synthetic data only'
              : 'Connected Firebase project'),
          if (widget.projectId.isNotEmpty) Text('Project: ${widget.projectId}'),
          if (widget.useEmulators)
            const Text(
                'The emulator does not send real emails or device notifications.'),
          const Divider(height: 40),
          const Text('Access and support',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const Text(
              'Administrators manage accounts and resources. Student messages, moods, journals and session notes have separate access restrictions.'),
          const SizedBox(height: 8),
          const Text(
              'Keyword flags require counsellor review. MindCare does not provide a diagnosis or guarantee immediate support.'),
        ]),
      ),
    );
  }
}
