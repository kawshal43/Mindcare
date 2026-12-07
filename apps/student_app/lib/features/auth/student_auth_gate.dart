import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../dashboard/student_dashboard_screen.dart';
import '../onboarding/welcome_screen.dart';
import 'student_auth_message.dart';

class StudentAuthGate extends StatefulWidget {
  const StudentAuthGate(
      {super.key,
      this.auth,
      this.messaging,
      this.push,
      this.wellbeing,
      this.onRetryConnection});

  final MindCareAuth? auth;
  final MindCareMessaging? messaging;
  final MindCarePush? push;
  final StudentWellbeing? wellbeing;
  final VoidCallback? onRetryConnection;

  @override
  State<StudentAuthGate> createState() => _StudentAuthGateState();
}

class _StudentAuthGateState extends State<StudentAuthGate> {
  Stream<String?>? _userIds;

  @override
  void initState() {
    super.initState();
    _userIds = widget.auth?.userIds;
  }

  @override
  void didUpdateWidget(covariant StudentAuthGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      _userIds = widget.auth?.userIds;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    if (auth == null) {
      return _AccountMessage(
        title: 'Connection unavailable',
        message: 'MindCare could not connect. Please try again.',
        onRetry: widget.onRetryConnection,
      );
    }
    return StreamBuilder<String?>(
      stream: _userIds,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _AccountMessage(
            title: 'Unable to restore your session',
            message: 'Please retry or sign out and sign in again.',
            onRetry: () => setState(() => _userIds = auth.userIds),
            onSignOut: auth.signOut,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _AccountLoading();
        }
        final userId = snapshot.data;
        if (userId == null) {
          // Discard all sign-in routes when the account changes.
          return Navigator(
            key: const ValueKey('student-sign-in'),
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => WelcomeScreen(auth: auth),
            ),
          );
        }
        return Navigator(
          key: ValueKey('student-$userId'),
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (context) => _StudentProfileGate(
              auth: auth,
              messaging: widget.messaging,
              push: widget.push,
              wellbeing: widget.wellbeing,
              userId: userId,
            ),
          ),
        );
      },
    );
  }
}

class _StudentProfileGate extends StatefulWidget {
  const _StudentProfileGate({
    required this.auth,
    required this.userId,
    this.messaging,
    this.push,
    this.wellbeing,
  });

  final MindCareAuth auth;
  final MindCareMessaging? messaging;
  final MindCarePush? push;
  final StudentWellbeing? wellbeing;
  final String userId;

  @override
  State<_StudentProfileGate> createState() => _StudentProfileGateState();
}

class _StudentProfileGateState extends State<_StudentProfileGate> {
  late Stream<UserProfile?> _profile = widget.auth.watchProfile(widget.userId);
  String _recoveryName = '';

  void _retry() {
    setState(() => _profile = widget.auth.watchProfile(widget.userId));
  }

  void _closeAccountRoutes() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile?>(
      stream: _profile,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          _closeAccountRoutes();
          return _AccountMessage(
            title: 'Unable to load your account',
            message: 'Please retry or sign out and sign in again.',
            onRetry: _retry,
            onSignOut: widget.auth.signOut,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _AccountLoading();
        }
        final profile = snapshot.data;
        if (profile == null) {
          _closeAccountRoutes();
          final needsVerification = widget.auth.emailVerificationRequired;
          return _AccountMessage(
            title: 'Finish setting up your account',
            message: needsVerification
                ? 'Verify your email using the link in your inbox, then enter your full name and complete your student profile. University email eligibility is checked when you finish.'
                : 'Your sign-in is saved. Enter your full name to complete your student profile. University email eligibility is checked when you finish.',
            initialDisplayName: _recoveryName,
            onDisplayNameChanged: (value) => _recoveryName = value,
            onSendVerification:
                needsVerification ? widget.auth.sendVerificationEmail : null,
            onRecover: (displayName) =>
                widget.auth.completeStudentProfile(displayName: displayName),
            onRetry: _retry,
            onSignOut: widget.auth.signOut,
          );
        }
        if (profile.uid != widget.userId || profile.role != 'student') {
          _closeAccountRoutes();
          return _AccountMessage(
            title: 'Student account required',
            message: 'Please use a student account to open this app.',
            onSignOut: widget.auth.signOut,
          );
        }
        if (!profile.isActive) {
          _closeAccountRoutes();
          return _AccountMessage(
            title: 'Account disabled',
            message: 'Contact the project administrator about your account.',
            onSignOut: widget.auth.signOut,
          );
        }
        return StudentDashboardScreen(
          key: ValueKey(profile.uid),
          auth: widget.auth,
          messaging: widget.messaging,
          push: widget.push,
          wellbeing: widget.wellbeing,
          profile: profile,
        );
      },
    );
  }
}

class _AccountLoading extends StatelessWidget {
  const _AccountLoading();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}

class _AccountMessage extends StatefulWidget {
  const _AccountMessage({
    required this.title,
    required this.message,
    this.onRetry,
    this.onRecover,
    this.onSignOut,
    this.initialDisplayName = '',
    this.onDisplayNameChanged,
    this.onSendVerification,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final Future<void> Function(String displayName)? onRecover;
  final Future<void> Function()? onSignOut;
  final String initialDisplayName;
  final ValueChanged<String>? onDisplayNameChanged;
  final Future<bool> Function()? onSendVerification;

  @override
  State<_AccountMessage> createState() => _AccountMessageState();
}

class _AccountMessageState extends State<_AccountMessage> {
  bool _busy = false;
  String? _error;
  String? _notice;
  bool _verificationFinished = false;
  bool _resending = false;
  final _formKey = GlobalKey<FormState>();
  late String _displayName = widget.initialDisplayName;

  Future<void> _sendVerification() async {
    if (_busy || widget.onSendVerification == null) return;
    setState(() {
      _busy = true;
      _resending = true;
      _error = null;
      _notice = null;
    });
    try {
      final sent = await widget.onSendVerification!();
      if (mounted) {
        setState(() {
          _verificationFinished = !sent;
          _notice = sent
              ? 'Verification email requested. Check your inbox, open the link, then complete your profile.'
              : 'No verification email was needed. Complete your profile to continue.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = studentAuthMessage(error));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _resending = false;
        });
      }
    }
  }

  void _recover() {
    if (_formKey.currentState?.validate() ?? false) {
      _run(() => widget.onRecover!(_displayName.trim()));
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action();
      if (mounted) {
        widget.onRetry?.call();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = studentAuthMessage(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                Text(widget.title,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Text(widget.message),
                if (_notice != null) ...[
                  const SizedBox(height: 12),
                  Semantics(liveRegion: true, child: Text(_notice!)),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 20),
                if (widget.onRecover != null)
                  Form(
                    key: _formKey,
                    child: TextFormField(
                      initialValue: widget.initialDisplayName,
                      decoration: const InputDecoration(labelText: 'Full name'),
                      enabled: !_busy,
                      keyboardType: TextInputType.name,
                      onChanged: (value) {
                        _displayName = value;
                        widget.onDisplayNameChanged?.call(value);
                      },
                      validator: (value) {
                        final name = value?.trim() ?? '';
                        if (name.isEmpty) {
                          return 'Enter your full name';
                        }
                        if (name.length > 80) {
                          return 'Use 80 characters or fewer for your name';
                        }
                        return null;
                      },
                    ),
                  ),
                if (widget.onRecover != null)
                  FilledButton(
                    onPressed: _busy ? null : _recover,
                    child: Text(_busy ? 'Please wait...' : 'Complete profile'),
                  ),
                if (widget.onRetry != null)
                  TextButton(
                    onPressed: _busy ? null : widget.onRetry,
                    child: const Text('Retry'),
                  ),
                if (widget.onSendVerification != null && !_verificationFinished)
                  TextButton(
                    onPressed: _busy ? null : _sendVerification,
                    child: Text(_resending
                        ? 'Sending verification...'
                        : 'Resend verification email'),
                  ),
                if (widget.onSignOut != null)
                  TextButton(
                    onPressed: _busy ? null : () => _run(widget.onSignOut!),
                    child: const Text('Sign out'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
