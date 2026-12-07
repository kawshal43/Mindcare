import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../app/admin_theme.dart';
import 'admin_password_reset_dialog.dart';

/// Admin login screen matching the MindCare "Admin Login • Simple" design.
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({
    super.key,
    required this.signIn,
    required this.resetPassword,
    this.sessionError,
  });

  final Future<void> Function(String email, String password) signIn;
  final Future<void> Function(String email) resetPassword;
  final String? sessionError;

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _hidePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) {
      return 'Please enter your admin email address.';
    }
    if (!email.contains('@') || !email.contains('.')) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Please enter your password.';
    }
    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  Future<void> _handleSignIn() async {
    if (_isSubmitting) {
      return;
    }

    setState(() {
      _errorMessage = null;
    });

    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    _passwordController.clear();

    String? errorMessage;
    try {
      await widget.signIn(email, password);
    } on FirebaseAuthException catch (error) {
      errorMessage = _signInError(error.code);
    } catch (_) {
      errorMessage = 'Could not sign in. Please try again.';
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isSubmitting = false;
      _errorMessage = errorMessage;
    });
  }

  String _signInError(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'invalid-email':
      case 'user-not-found':
      case 'wrong-password':
        return 'Incorrect email or password. Please try again.';
      case 'admin-access-required':
        return 'This account does not have administrator access.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'network-request-failed':
        return 'Check your internet connection and try again.';
      case 'too-many-requests':
        return 'Too many sign-in attempts. Please try again later.';
      default:
        return 'Could not sign in. Please try again.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminTheme.pageBackground,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWideScreen = constraints.maxWidth >= 860;

          if (isWideScreen) {
            return Row(
              children: [
                Expanded(
                  flex: 5,
                  child: _buildBrandPanel(),
                ),
                Expanded(
                  flex: 6,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: _buildLoginCard(),
                    ),
                  ),
                ),
              ],
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  Center(
                    child: Image.asset(
                      'assets/images/mindcare_logo.png',
                      width: 240,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'A simpler way to manage care.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AdminTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(child: _buildLoginCard()),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBrandPanel() {
    return Container(
      height: double.infinity,
      decoration: const BoxDecoration(
        color: AdminTheme.surfaceWhite,
        borderRadius: BorderRadius.horizontal(
          right: Radius.circular(32),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 24,
            offset: Offset(4, 0),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 72),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/mindcare_logo.png',
                  width: 280,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 32),
                const Text(
                  'A simpler way to\nmanage care.',
                  style: TextStyle(
                    fontSize: 38,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: AdminTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Admin access, counsellor accounts and\nusers — all in one place.',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: AdminTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 72),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildAccentPill(AdminTheme.accentGreen),
                    const SizedBox(width: 10),
                    _buildAccentPill(AdminTheme.accentPurple),
                    const SizedBox(width: 10),
                    _buildAccentPill(AdminTheme.accentOrange),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccentPill(Color color) {
    return Container(
      width: 78,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
    );
  }

  Widget _buildLoginCard() {
    final errorMessage = _errorMessage ?? widget.sessionError;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Container(
        padding: const EdgeInsets.all(36),
        decoration: BoxDecoration(
          color: AdminTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AdminTheme.borderColor),
          boxShadow: const [
            BoxShadow(
              color: Color(0x080F172A),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AdminTheme.primaryBlue,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Admin Login',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AdminTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Sign in to your MindCare admin account.',
                style: TextStyle(
                  fontSize: 13,
                  color: AdminTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 28),
              if (errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    errorMessage,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AdminTheme.statusDisabled,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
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
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: _validateEmail,
                decoration: const InputDecoration(
                  hintText: 'you@example.com',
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
                obscureText: _hidePassword,
                textInputAction: TextInputAction.done,
                validator: _validatePassword,
                onFieldSubmitted: (_) => _handleSignIn(),
                decoration: InputDecoration(
                  hintText: '••••••••',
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
              SizedBox(
                height: 44,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF3369FA),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                  ),
                  onPressed: _isSubmitting ? null : _handleSignIn,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Sign In'),
                ),
              ),
              const SizedBox(height: 18),
              TextButton(
                onPressed: _isSubmitting
                    ? null
                    : () => showDialog<void>(
                          context: context,
                          builder: (context) => AdminPasswordResetDialog(
                            resetPassword: widget.resetPassword,
                            initialEmail: _emailController.text.trim(),
                          ),
                        ),
                child: const Text('Forgot password?'),
              ),
              const Text(
                'Administrator access only • No public sign-up',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AdminTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
