import 'package:flutter/material.dart';

import 'admin_auth.dart';
import 'admin_email_change_dialog.dart';

class AdminAccountDialog extends StatefulWidget {
  const AdminAccountDialog(
      {super.key, required this.auth, required this.account});

  final AdminAuth auth;
  final AdminAccount account;

  @override
  State<AdminAccountDialog> createState() => _AdminAccountDialogState();
}

class _AdminAccountDialogState extends State<AdminAccountDialog> {
  final _nameForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  late AdminAccount _account;
  bool _isSaving = false;
  String? _error;
  String? _message;

  @override
  void initState() {
    super.initState();
    _account = widget.account;
    _nameController = TextEditingController(text: _account.displayName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _clearPasswords() {
    _currentPasswordController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();
  }

  Future<void> _saveName() async {
    if (_isSaving || !_nameForm.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _error = null;
      _message = null;
    });
    try {
      final account = await widget.auth.updateDisplayName(
        _nameController.text,
        expectedUid: _account.uid,
      );
      if (!mounted) return;
      setState(() {
        _account = account;
        _nameController.text = account.displayName;
        _message = 'Profile name saved.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save your name. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changePassword() async {
    if (_isSaving || !_passwordForm.currentState!.validate()) return;
    final currentPassword = _currentPasswordController.text;
    final newPassword = _newPasswordController.text;
    _clearPasswords();
    setState(() {
      _isSaving = true;
      _error = null;
      _message = null;
    });
    try {
      await widget.auth.changePassword(
        currentPassword,
        newPassword,
        expectedUid: _account.uid,
      );
      if (mounted) {
        setState(() => _message =
            'Password changed. Use your new password next time you sign in.');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = error is StateError
            ? error.message.toString()
            : 'Could not change your password. Check your current password and retry.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _refreshAccount() async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _error = null;
      _message = null;
    });
    try {
      final account =
          await widget.auth.refreshAccount(expectedUid: _account.uid);
      if (!mounted) return;
      setState(() {
        _account = account;
        _nameController.text = account.displayName;
        _message = 'Account details refreshed.';
      });
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'Could not refresh your account. Please sign in again.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _openEmailChange() async {
    if (_isSaving) return;
    await showDialog<void>(
      context: context,
      builder: (context) =>
          AdminEmailChangeDialog(auth: widget.auth, account: _account),
    );
    if (mounted) await _refreshAccount();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Account settings'),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sign-in email: ${_account.email}'),
            TextButton(
                onPressed: _isSaving ? null : _openEmailChange,
                child: const Text('Change email')),
            const SizedBox(height: 16),
            Form(
              key: _nameForm,
              child: TextFormField(
                key: const ValueKey('admin-profile-name'),
                controller: _nameController,
                enabled: !_isSaving,
                decoration: const InputDecoration(labelText: 'Full name'),
                maxLength: 80,
                validator: (value) {
                  final name = (value ?? '').trim();
                  if (name.isEmpty || name.length > 80) {
                    return 'Enter a name between 1 and 80 characters.';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
                onPressed: _isSaving ? null : _saveName,
                child: const Text('Save name')),
            const Divider(height: 32),
            const Text('Change password',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Form(
              key: _passwordForm,
              child: Column(
                children: [
                  TextFormField(
                    key: const ValueKey('admin-current-password'),
                    controller: _currentPasswordController,
                    enabled: !_isSaving,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration:
                        const InputDecoration(labelText: 'Current password'),
                    validator: (value) => (value ?? '').isEmpty
                        ? 'Enter your current password.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('admin-new-password'),
                    controller: _newPasswordController,
                    enabled: !_isSaving,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration:
                        const InputDecoration(labelText: 'New password'),
                    validator: (value) {
                      final password = value ?? '';
                      if (password.length < 8 || password.length > 4096) {
                        return 'Use 8 to 4096 characters.';
                      }
                      if (password == _currentPasswordController.text) {
                        return 'Choose a different password.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('admin-confirm-password'),
                    controller: _confirmPasswordController,
                    enabled: !_isSaving,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                        labelText: 'Confirm new password'),
                    validator: (value) => value != _newPasswordController.text
                        ? 'The new passwords must match.'
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: _isSaving ? null : _changePassword,
                child: const Text('Update password')),
            if (_isSaving)
              const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Updating account...')),
            if (_error != null)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error))),
            if (_message != null)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_message!)),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _isSaving ? null : _refreshAccount,
            child: const Text('Refresh account')),
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close')),
      ],
    );
  }
}
