import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../auth/forgot_password_screen.dart';
import '../auth/student_auth_message.dart';

class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key, this.auth, this.profile, this.push});

  final MindCareAuth? auth;
  final UserProfile? profile;
  final MindCarePush? push;

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  late bool _anonymousChat = widget.profile?.anonymousChat ?? true;
  late bool _notifications = widget.profile?.notificationsEnabled ?? true;
  bool _busy = false;
  String? _error;
  String? _pushMessage;

  @override
  void didUpdateWidget(covariant StudentProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.profile != oldWidget.profile) {
      _anonymousChat = widget.profile?.anonymousChat ?? true;
      _notifications = widget.profile?.notificationsEnabled ?? true;
    }
    if (widget.profile?.uid != oldWidget.profile?.uid) {
      _busy = false;
      _error = null;
      _pushMessage = null;
    }
  }

  Future<void> _run(
    Future<void> Function(MindCareAuth auth) action, {
    String? successMessage,
  }) async {
    if (_busy) {
      return;
    }
    final auth = widget.auth;
    if (auth == null) {
      setState(() =>
          _error = 'Account settings are unavailable. Please try again later.');
      return;
    }
    final studentId = widget.profile?.uid;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(auth);
      if (mounted &&
          widget.profile?.uid == studentId &&
          successMessage != null) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (error) {
      if (mounted && widget.profile?.uid == studentId) {
        setState(() => _error = studentAuthMessage(error));
      }
    } finally {
      if (mounted && widget.profile?.uid == studentId) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _savePreferences(bool anonymousChat, bool notifications) async {
    final studentId = widget.profile?.uid;
    await _run((auth) async {
      await auth.savePreferences(
          anonymousChat: anonymousChat, notificationsEnabled: notifications);
      if (mounted && widget.profile?.uid == studentId) {
        setState(() {
          _anonymousChat = anonymousChat;
          _notifications = notifications;
        });
      }
    });
  }

  Future<void> _enableDeviceNotifications() async {
    final push = widget.push;
    if (push == null) {
      setState(() =>
          _pushMessage = 'This build supports in-app notifications only.');
      return;
    }
    final studentId = widget.profile?.uid;
    await _run((auth) async {
      final status = await push.enable();
      if (!mounted || widget.profile?.uid != studentId) return;
      final enabled = status == PushSetupStatus.enabled;
      await auth.savePreferences(
          anonymousChat: _anonymousChat, notificationsEnabled: enabled);
      if (!mounted || widget.profile?.uid != studentId) return;
      setState(() {
        _notifications = enabled;
        if (status == PushSetupStatus.enabled) {
          _pushMessage =
              'Device notifications enabled. Delivery can still be delayed.';
        } else if (status == PushSetupStatus.permissionDenied) {
          _pushMessage =
              'Permission was not granted. In-app updates remain available.';
        } else {
          _pushMessage =
              'Device notifications are unavailable on this device or build. In-app updates remain available.';
        }
      });
    });
  }

  Future<void> _changeDevicePreference(bool enabled) async {
    if (enabled) {
      setState(() => _pushMessage =
          'Use Enable device notifications to request permission on this device.');
      return;
    }
    final studentId = widget.profile?.uid;
    await _run((auth) async {
      await auth.savePreferences(
          anonymousChat: _anonymousChat, notificationsEnabled: false);
      if (!mounted || widget.profile?.uid != studentId) return;
      setState(() {
        _notifications = false;
        _pushMessage =
            'Device notifications are off. In-app updates remain available.';
      });
      await widget.push?.disable();
    });
  }

  Future<void> _editName() async {
    final formKey = GlobalKey<FormState>();
    String studentName = widget.profile?.displayName ?? '';
    final savedName = await showDialog<String>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Personal information'),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: studentName,
            decoration: const InputDecoration(labelText: 'Full name'),
            keyboardType: TextInputType.name,
            onChanged: (value) => studentName = value,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Enter your full name';
              }
              if (value.trim().length > 80) {
                return 'Use 80 characters or fewer for your name';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, studentName.trim());
              }
            },
            child: const Text('Save name'),
          ),
        ],
      ),
    );
    if (savedName != null && mounted) {
      await _run((auth) => auth.updateDisplayName(savedName),
          successMessage: 'Name saved.');
    }
  }

  Future<void> _changePassword() async {
    final formKey = GlobalKey<FormState>();
    String currentPassword = '';
    String newPassword = '';
    final passwords = await showDialog<List<String>>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change password'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  decoration:
                      const InputDecoration(labelText: 'Current password'),
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  onChanged: (value) => currentPassword = value,
                  validator: (value) => value == null || value.isEmpty
                      ? 'Enter your current password'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  decoration: const InputDecoration(
                      labelText: 'New password',
                      helperText:
                          'Use 8+ characters, including a number and a symbol.',
                      helperMaxLines: 2,
                      errorMaxLines: 2),
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  onChanged: (value) => newPassword = value,
                  validator: (value) {
                    final password = value ?? '';
                    if (password.length < 8 ||
                        !RegExp(r'[0-9]').hasMatch(password) ||
                        !RegExp(r'[^\w\s]|_').hasMatch(password)) {
                      return 'Use 8+ characters, including a number and a symbol.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  decoration:
                      const InputDecoration(labelText: 'Confirm new password'),
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Confirm your new password';
                    }
                    if (value != newPassword) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, [currentPassword, newPassword]);
              }
            },
            child: const Text('Change password'),
          ),
        ],
      ),
    );
    if (passwords != null && mounted) {
      await _run((auth) => auth.changePassword(passwords[0], passwords[1]),
          successMessage: 'Password changed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            children: [
              const Text('MY ACCOUNT',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1469FF))),
              const SizedBox(height: 12),
              const Text('Profile & privacy',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF14223B),
                      letterSpacing: -0.5)),
              const SizedBox(height: 8),
              const Text('Your wellbeing, your choices.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF7C8798))),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      radius: 32,
                      backgroundColor: Color(0xFFE5DECF),
                      child: Icon(Icons.person,
                          color: Color(0xFF14223B), size: 38),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.profile?.displayName ?? 'Student',
                              style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF14223B))),
                          const SizedBox(height: 8),
                          const Text('Open University Of Sri Lanka',
                              style: TextStyle(
                                  fontSize: 12, color: Color(0xFF7C8798))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text('Account settings',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF14223B))),
                    ),
                    _setting(
                      title: 'Personal information',
                      subtitle: 'Edit your account details',
                      icon: Icons.person_outline,
                      onTap: _editName,
                    ),
                    const SizedBox(height: 8),
                    _setting(
                      title: 'Security',
                      subtitle: 'Protect your account',
                      icon: Icons.shield_outlined,
                      onTap: _changePassword,
                    ),
                    const SizedBox(height: 8),
                    _setting(
                      title: 'Password reset',
                      subtitle: 'Request a reset email',
                      icon: Icons.mail_outline,
                      onTap: () =>
                          Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (context) => ForgotPasswordScreen(
                            auth: widget.auth, backLabel: 'Back to profile'),
                      )),
                    ),
                    const SizedBox(height: 8),
                    _setting(
                      title: 'Anonymous chat',
                      subtitle: 'Hide my name in new conversations',
                      icon: Icons.lock_outline,
                      highlightedIcon: true,
                      value: _anonymousChat,
                      onChanged: (value) =>
                          _savePreferences(value, _notifications),
                    ),
                    const SizedBox(height: 8),
                    _setting(
                      title: 'Device notifications',
                      subtitle:
                          'In-app updates remain available when this is off',
                      icon: Icons.notifications_none_rounded,
                      value: _notifications,
                      onChanged: _changeDevicePreference,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _enableDeviceNotifications,
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Enable device notifications'),
                    ),
                    const SizedBox(height: 8),
                    Text(_pushMessage ??
                        (widget.push == null
                            ? 'This build supports in-app notifications only.'
                            : 'Enable device notifications to request permission. Updates stay available in the notification list.')),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF0FF),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        color: Color(0xFF1469FF), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _anonymousChat
                            ? 'Anonymous chat is enabled for new conversations. Existing conversations keep their saved display name. Safety concerns may need authorised follow-up.'
                            : 'Anonymous chat is disabled for new conversations. Existing conversations keep their saved display name. Safety concerns may need authorised follow-up.',
                        style: const TextStyle(
                            fontSize: 12,
                            height: 1.6,
                            color: Color(0xFF7C8798)),
                      ),
                    ),
                  ],
                ),
              ),
              if (_busy) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                Semantics(
                    liveRegion: true,
                    child: Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error))),
              ],
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _run((auth) => auth.signOut()),
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _setting({
    required String title,
    required String subtitle,
    required IconData icon,
    VoidCallback? onTap,
    bool highlightedIcon = false,
    bool? value,
    ValueChanged<bool>? onChanged,
  }) {
    return Material(
      color: const Color(0xFFEAF0FF),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy ? null : onTap ?? () => onChanged!(!value!),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: highlightedIcon
                      ? const Color(0xFFFFB04F)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon,
                    color: highlightedIcon
                        ? const Color(0xFF14223B)
                        : const Color(0xFF1469FF),
                    size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF14223B))),
                    const SizedBox(height: 7),
                    Text(subtitle,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF7C8798))),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (onChanged != null)
                Switch.adaptive(
                  value: value!,
                  onChanged: _busy ? null : onChanged,
                  activeTrackColor: const Color(0xFF1469FF),
                  activeThumbColor: Colors.white,
                )
              else
                const Icon(Icons.chevron_right,
                    color: Color(0xFF1469FF), size: 24),
            ],
          ),
        ),
      ),
    );
  }
}
