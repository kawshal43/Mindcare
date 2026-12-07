import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../../app/admin_theme.dart';

/// Counsellor account creation form matching "Add Counsellor • Simple".
class AddCounsellorScreen extends StatefulWidget {
  const AddCounsellorScreen({
    super.key,
    required this.onCreateCounsellor,
    required this.onCancel,
  });

  final Future<void> Function({
    required String fullName,
    required String email,
    required String password,
  }) onCreateCounsellor;
  final VoidCallback onCancel;

  @override
  State<AddCounsellorScreen> createState() => _AddCounsellorScreenState();
}

class _AddCounsellorScreenState extends State<AddCounsellorScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _hidePassword = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateFullName(String? value) {
    final name = (value ?? '').trim();
    if (name.isEmpty) {
      return 'Please enter the counsellor\'s full name.';
    }
    if (name.length > 80) {
      return 'Full name must be 80 characters or fewer.';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final email = (value ?? '').trim().toLowerCase();
    if (email.isEmpty) {
      return 'Please enter an email address.';
    }
    if (email.length > 254 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Please enter an initial password.';
    }
    if (password.length < 8 || password.length > 4096) {
      return 'Password must be 8 to 4096 characters.';
    }
    return null;
  }

  Future<void> _handleCreateAccount() async {
    final form = _formKey.currentState;
    if (_isSubmitting || form == null || !form.validate()) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    final password = _passwordController.text;
    _passwordController.clear();
    try {
      await widget.onCreateCounsellor(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        password: password,
      );
      if (mounted) {
        _fullNameController.clear();
        _emailController.clear();
      }
    } on FirebaseFunctionsException catch (error) {
      final message = switch (error.code) {
        'already-exists' => 'An account already uses this email address.',
        'invalid-argument' =>
          'Check the name, email and password and try again.',
        'unauthenticated' => 'Sign in again to create a counsellor account.',
        'permission-denied' => 'Administrator permission is required.',
        'failed-precondition' => 'The existing account needs review.',
        'aborted' => 'An account change is in progress. Please retry.',
        _ => 'Could not confirm account setup. Retry with the same details.',
      };
      _showError(message);
    } catch (_) {
      _showError(
          'Could not confirm account setup. Retry with the same details.');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Add Counsellor',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: AdminTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Create an account so a counsellor can sign in securely.',
          style: TextStyle(
            fontSize: 13,
            color: AdminTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 820;
            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: _buildFormCard()),
                  const SizedBox(width: 24),
                  Expanded(flex: 3, child: _buildAccountAccessCard()),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildFormCard(),
                const SizedBox(height: 20),
                _buildAccountAccessCard(),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AdminTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AdminTheme.borderColor),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Counsellor details',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enter the account details below.',
              style: TextStyle(
                fontSize: 13,
                color: AdminTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Full name',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _fullNameController,
              enabled: !_isSubmitting,
              textInputAction: TextInputAction.next,
              validator: _validateFullName,
              decoration: const InputDecoration(
                hintText: 'Enter counsellor\'s full name',
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Email address',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _emailController,
              enabled: !_isSubmitting,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: _validateEmail,
              decoration: const InputDecoration(
                hintText: 'name@example.com',
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Password',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _passwordController,
              enabled: !_isSubmitting,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              validator: _validatePassword,
              onFieldSubmitted: (_) => _handleCreateAccount(),
              decoration: InputDecoration(
                hintText: 'Enter password',
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() {
                      _hidePassword = !_hidePassword;
                    });
                  },
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                    color: AdminTheme.textSecondary,
                  ),
                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                ),
              ),
            ),
            const SizedBox(height: 28),
            const Divider(color: AdminTheme.borderColor),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 180,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _handleCreateAccount,
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Create Account'),
                  ),
                ),
                SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: _isSubmitting ? null : widget.onCancel,
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountAccessCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AdminTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AdminTheme.borderColor),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Account access',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AdminTheme.textPrimary,
            ),
          ),
          SizedBox(height: 14),
          Text(
            'Only admins can create counsellor accounts.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AdminTheme.textSecondary,
            ),
          ),
          SizedBox(height: 14),
          Text(
            'Students register through the student app.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AdminTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
