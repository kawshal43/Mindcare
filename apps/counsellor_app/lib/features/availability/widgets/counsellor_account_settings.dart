import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../../../app/theme.dart';

class CounsellorAccountSettings extends StatefulWidget {
  const CounsellorAccountSettings({
    super.key,
    required this.profile,
    required this.auth,
    this.enabled = true,
  });

  final UserProfile profile;
  final MindCareAuth? auth;
  final bool enabled;

  @override
  State<CounsellorAccountSettings> createState() =>
      _CounsellorAccountSettingsState();
}

class _CounsellorAccountSettingsState extends State<CounsellorAccountSettings> {
  final _nameFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _editingName = false;
  bool _editingPassword = false;
  bool _savingName = false;
  bool _savingPassword = false;
  String? _expectedName;
  String? _nameMessage;
  String? _nameError;
  String? _passwordMessage;
  String? _passwordError;
  int _accountVersion = 0;

  bool get _isBusy => _savingName || _expectedName != null || _savingPassword;
  bool get _canEdit => widget.enabled && widget.auth != null && !_isBusy;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.profile.displayName;
  }

  @override
  void didUpdateWidget(covariant CounsellorAccountSettings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.uid != widget.profile.uid ||
        oldWidget.profile.role != widget.profile.role ||
        oldWidget.profile.status != widget.profile.status ||
        oldWidget.auth != widget.auth) {
      _accountVersion++;
      _clearPasswordFields();
      _nameController.text = widget.profile.displayName;
      _editingName = false;
      _editingPassword = false;
      _savingName = false;
      _savingPassword = false;
      _expectedName = null;
      _nameMessage = null;
      _nameError = null;
      _passwordMessage = null;
      _passwordError = null;
    } else if (_expectedName != null &&
        widget.profile.displayName == _expectedName) {
      _confirmName();
    } else if (!_editingName) {
      _nameController.text = widget.profile.displayName;
    }
  }

  @override
  void dispose() {
    _accountVersion++;
    _nameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool _sameAccount(String uid, int version) {
    return mounted &&
        widget.profile.uid == uid &&
        widget.profile.isActive &&
        widget.profile.role == 'counsellor' &&
        version == _accountVersion;
  }

  void _clearPasswordFields() {
    _currentPasswordController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();
  }

  void _confirmName() {
    _expectedName = null;
    _nameController.text = widget.profile.displayName;
    _nameMessage = 'Profile name saved.';
  }

  Future<void> _saveName() async {
    final auth = widget.auth;
    if (!_canEdit || auth == null) return;
    if (!(_nameFormKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final uid = widget.profile.uid;
    final version = _accountVersion;
    final name = _nameController.text.trim();
    setState(() {
      _savingName = true;
      _expectedName = name;
      _nameError = null;
      _nameMessage = null;
    });
    try {
      await auth.updateDisplayName(name);
      if (!_sameAccount(uid, version)) return;
      if (widget.profile.displayName == name) setState(_confirmName);
    } catch (_) {
      if (_sameAccount(uid, version)) {
        setState(() {
          _expectedName = null;
          _nameError = 'Could not save your profile name. Please retry.';
        });
      }
    } finally {
      if (_sameAccount(uid, version)) setState(() => _savingName = false);
    }
  }

  Future<void> _changePassword() async {
    final auth = widget.auth;
    if (!_canEdit || auth == null) return;
    if (!(_passwordFormKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final uid = widget.profile.uid;
    final version = _accountVersion;
    setState(() {
      _savingPassword = true;
      _passwordMessage = null;
      _passwordError = null;
    });
    try {
      await auth.changePassword(
          _currentPasswordController.text, _newPasswordController.text);
      if (_sameAccount(uid, version)) {
        setState(() {
          _clearPasswordFields();
          _editingPassword = false;
          _passwordMessage = 'Password changed.';
        });
      }
    } catch (error) {
      if (_sameAccount(uid, version)) {
        setState(() => _passwordError = error is StateError
            ? error.message.toString()
            : 'Could not change your password. Please retry.');
      }
    } finally {
      if (_sameAccount(uid, version)) setState(() => _savingPassword = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: AppColors.surface, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Account settings',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          TextButton(
            onPressed: !_canEdit
                ? null
                : () => setState(() {
                      _editingName = true;
                      _editingPassword = false;
                      _passwordError = null;
                      _passwordMessage = null;
                    }),
            child: const Text('Edit profile name'),
          ),
          TextButton(
            onPressed: !_canEdit
                ? null
                : () => setState(() {
                      _editingPassword = true;
                      _editingName = false;
                      _passwordMessage = null;
                      _nameError = null;
                    }),
            child: const Text('Change password'),
          ),
        ]),
        if (widget.auth == null) const Text('Account updates are unavailable.'),
        if (_editingName) ...[
          const SizedBox(height: 12),
          Form(
              key: _nameFormKey,
              child: Column(children: [
                TextFormField(
                  key: const ValueKey('profile-name'),
                  controller: _nameController,
                  enabled: _canEdit,
                  maxLength: 80,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _nameMessage = null),
                  onFieldSubmitted: (_) => _saveName(),
                  decoration: const InputDecoration(labelText: 'Profile name'),
                  validator: (value) {
                    final name = value?.trim() ?? '';
                    if (name.isEmpty || name.length > 80) {
                      return 'Enter a name between 1 and 80 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  ElevatedButton(
                      onPressed: _canEdit ? _saveName : null,
                      child: const Text('Save profile name')),
                  TextButton(
                      onPressed: !_canEdit
                          ? null
                          : () => setState(() {
                                _editingName = false;
                                _nameController.text =
                                    widget.profile.displayName;
                                _nameError = null;
                              }),
                      child: const Text('Cancel name edit')),
                ]),
              ])),
          if (_savingName) const Text('Saving profile name...'),
          if (!_savingName && _expectedName != null)
            const Text('Waiting for your saved profile to refresh.'),
        ],
        if (_nameError != null)
          Text(_nameError!, style: const TextStyle(color: AppColors.errorRed)),
        if (_nameMessage != null) Text(_nameMessage!),
        if (_editingPassword) ...[
          const SizedBox(height: 12),
          const Text('Confirm your current password to change it.'),
          const SizedBox(height: 12),
          Form(
              key: _passwordFormKey,
              child: Column(children: [
                TextFormField(
                  key: const ValueKey('current-password'),
                  controller: _currentPasswordController,
                  enabled: _canEdit,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  decoration:
                      const InputDecoration(labelText: 'Current password'),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Enter your current password.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('new-password'),
                  controller: _newPasswordController,
                  enabled: _canEdit,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'New password'),
                  validator: (value) {
                    if ((value ?? '').length < 6) {
                      return 'Use at least 6 characters.';
                    }
                    if (value == _currentPasswordController.text) {
                      return 'Choose a different password.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('confirm-password'),
                  controller: _confirmPasswordController,
                  enabled: _canEdit,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _changePassword(),
                  decoration:
                      const InputDecoration(labelText: 'Confirm new password'),
                  validator: (value) => value != _newPasswordController.text
                      ? 'New passwords do not match.'
                      : null,
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  ElevatedButton(
                      onPressed: _canEdit ? _changePassword : null,
                      child: Text(_savingPassword
                          ? 'Changing password...'
                          : 'Save new password')),
                  TextButton(
                      onPressed: !_canEdit
                          ? null
                          : () => setState(() {
                                _clearPasswordFields();
                                _editingPassword = false;
                                _passwordError = null;
                              }),
                      child: const Text('Cancel password change')),
                ]),
              ])),
        ],
        if (_passwordError != null)
          Text(_passwordError!,
              style: const TextStyle(color: AppColors.errorRed)),
        if (_passwordMessage != null) Text(_passwordMessage!),
      ]),
    );
  }
}
