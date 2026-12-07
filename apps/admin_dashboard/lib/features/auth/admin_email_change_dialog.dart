import 'package:flutter/material.dart';

import 'admin_auth.dart';

class AdminEmailChangeDialog extends StatefulWidget {
  const AdminEmailChangeDialog(
      {super.key, required this.auth, required this.account});

  final AdminAuth auth;
  final AdminAccount account;

  @override
  State<AdminEmailChangeDialog> createState() => _AdminEmailChangeDialogState();
}

class _AdminEmailChangeDialogState extends State<AdminEmailChangeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  late AdminAccount _account;
  String? _pendingEmail;
  bool _isUpdating = false;
  String? _message;
  String? _error;

  @override
  void initState() {
    super.initState();
    _account = widget.account;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool _isConfirmed(AdminAccount account) {
    return _pendingEmail != null &&
        account.emailVerified &&
        account.email.toLowerCase() == _pendingEmail!.toLowerCase();
  }

  Future<void> _requestChange() async {
    if (_isUpdating || !_formKey.currentState!.validate()) return;
    final requestedEmail = _emailController.text.trim();
    final currentPassword = _passwordController.text;
    _passwordController.clear();
    setState(() {
      _isUpdating = true;
      _error = null;
      _message = null;
    });
    try {
      final account = await widget.auth.requestEmailChange(
        requestedEmail,
        currentPassword,
        expectedUid: _account.uid,
      );
      if (!mounted) return;
      setState(() {
        _account = account;
        _pendingEmail = requestedEmail;
        _message =
            'If this address can be used, Firebase will send a verification link. Your sign-in email changes only after verification.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Could not confirm an email-change request. Check your current password and try again.');
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _checkVerifiedEmail() async {
    if (_isUpdating) return;
    setState(() {
      _isUpdating = true;
      _error = null;
      _message = null;
    });
    try {
      final account =
          await widget.auth.refreshAccount(expectedUid: _account.uid);
      if (!mounted) return;
      setState(() {
        _account = account;
        if (_isConfirmed(account)) {
          _pendingEmail = null;
          _emailController.clear();
          _message = 'Firebase confirmed the new sign-in email.';
        } else if (_pendingEmail != null) {
          _message =
              'Firebase has not confirmed the requested address. Open the verification link, then check again.';
        } else {
          _message = 'Current email refreshed from Firebase.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Could not refresh your email. You may need to sign in again after verification.');
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change sign-in email'),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Current sign-in email: ${_account.email}'),
            Text(_account.emailVerified
                ? 'Current address: verified'
                : 'Current address: not verified'),
            if (_pendingEmail != null) ...[
              const SizedBox(height: 12),
              Text('Verification requested for: $_pendingEmail'),
            ],
            const SizedBox(height: 16),
            const Text(
                'Open the link in the new address inbox, then check the verified email below. Firebase may ask you to sign in again with the new address.'),
            const SizedBox(height: 16),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    key: const ValueKey('admin-new-email'),
                    controller: _emailController,
                    enabled: !_isUpdating,
                    keyboardType: TextInputType.emailAddress,
                    decoration:
                        const InputDecoration(labelText: 'New email address'),
                    validator: (value) {
                      final email = (value ?? '').trim();
                      if (email.length > 254 ||
                          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                              .hasMatch(email)) {
                        return 'Enter a valid email address.';
                      }
                      if (email.toLowerCase() == _account.email.toLowerCase()) {
                        return 'Enter a different email address.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('admin-email-current-password'),
                    controller: _passwordController,
                    enabled: !_isUpdating,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration:
                        const InputDecoration(labelText: 'Current password'),
                    validator: (value) {
                      if ((value ?? '').isEmpty || value!.length > 4096) {
                        return 'Enter your current password.';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: _isUpdating ? null : _requestChange,
                child: const Text('Request verification link')),
            if (_isUpdating)
              const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Checking with Firebase...')),
            if (_message != null)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_message!)),
            if (_error != null)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error))),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _isUpdating ? null : _checkVerifiedEmail,
            child: const Text('Check verified email')),
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close email change')),
      ],
    );
  }
}
