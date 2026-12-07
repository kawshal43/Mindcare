import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../features/auth/screens/login_screen.dart';
import 'counsellor_shell.dart';
import 'theme.dart';

class MindCareCounsellorApp extends StatefulWidget {
  const MindCareCounsellorApp({
    super.key,
    this.auth,
    this.messaging,
    this.push,
  });

  final MindCareAuth? auth;
  final MindCareMessaging? messaging;
  final MindCarePush? push;

  @override
  State<MindCareCounsellorApp> createState() => _MindCareCounsellorAppState();
}

class _MindCareCounsellorAppState extends State<MindCareCounsellorApp> {
  late final MindCareAuth _auth;
  late Stream<String?> _userIds;
  int _retryNumber = 0;
  bool _isCheckingSignIn = false;
  bool _isSigningOut = false;
  String? _sessionActionError;

  @override
  void initState() {
    super.initState();
    _auth = widget.auth ?? MindCareAuth();
    _userIds = _auth.userIds;
  }

  void _retrySession() {
    setState(() {
      _userIds = _auth.userIds;
      _retryNumber++;
      _sessionActionError = null;
    });
  }

  Future<void> _signIn(String email, String password) async {
    setState(() {
      _isCheckingSignIn = true;
    });
    try {
      await _auth.signIn(email, password, role: 'counsellor');
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingSignIn = false;
        });
      }
    }
  }

  Future<void> _signOutFromGate() async {
    if (_isSigningOut) {
      return;
    }
    setState(() {
      _isSigningOut = true;
      _sessionActionError = null;
    });
    try {
      await _auth.signOut();
    } catch (_) {
      if (mounted) {
        setState(() {
          _sessionActionError = 'Could not sign out. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSigningOut = false;
        });
      }
    }
  }

  Widget _loading() {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }

  Widget _sessionMessage(String message) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(message, textAlign: TextAlign.center),
                  if (_sessionActionError != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _sessionActionError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.errorRed),
                    ),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isSigningOut ? null : _retrySession,
                    child: const Text('Retry'),
                  ),
                  TextButton(
                    onPressed: _isSigningOut ? null : _signOutFromGate,
                    child: Text(_isSigningOut ? 'Signing out...' : 'Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindCare Counsellor',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      builder: (context, child) {
        final content = child ?? const SizedBox.shrink();
        if (kIsWeb && FirebaseConnection.useEmulators) {
          return Padding(
              padding: const EdgeInsets.only(bottom: 64), child: content);
        }
        return content;
      },
      home: StreamBuilder<String?>(
        stream: _userIds,
        builder: (context, userSnapshot) {
          if (userSnapshot.hasError) {
            return _sessionMessage('Could not verify your session. Try again.');
          }
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return _loading();
          }
          final uid = userSnapshot.data;
          if (uid == null || _isCheckingSignIn) {
            return LoginScreen(
                signIn: _signIn, resetPassword: _auth.resetPassword);
          }

          return StreamBuilder<UserProfile?>(
            key: ValueKey('$uid-$_retryNumber'),
            stream: _auth.watchProfile(uid),
            builder: (context, profileSnapshot) {
              if (profileSnapshot.hasError) {
                return _sessionMessage(
                  'Could not load your counsellor profile. Try again.',
                );
              }
              if (profileSnapshot.connectionState == ConnectionState.waiting) {
                return _loading();
              }
              final profile = profileSnapshot.data;
              if (profile == null || profile.uid != uid) {
                return _sessionMessage(
                  'Your counsellor profile is not ready. Contact the project administrator.',
                );
              }
              if (!profile.isActive) {
                return _sessionMessage(
                  'This account is disabled. Contact the project administrator.',
                );
              }
              if (profile.role != 'counsellor') {
                return _sessionMessage(
                  'This account does not have counsellor access.',
                );
              }
              return CounsellorShell(
                key: ValueKey(uid),
                profile: profile,
                auth: _auth,
                messaging: widget.messaging,
                push: widget.push,
                onSignOut: _auth.signOut,
              );
            },
          );
        },
      ),
    );
  }
}
