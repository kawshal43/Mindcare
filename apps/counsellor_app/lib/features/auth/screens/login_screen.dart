import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/mock_data.dart';
import '../../../shared/widgets/code_avatar.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/responsive_page.dart';
import '../../../shared/widgets/status_badge.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.signIn});

  final Future<void> Function(String email, String password) signIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _hidePassword = true;
  bool _isSigningIn = false;
  String? _signInError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your university email.';
    }
    if (!trimmed.contains('@') || !trimmed.contains('.')) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) {
      return 'Please enter your password.';
    }
    if (text.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  Future<void> _handleSignIn() async {
    if (_isSigningIn) {
      return;
    }
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    setState(() {
      _isSigningIn = true;
      _signInError = null;
    });
    try {
      await widget.signIn(
        _emailController.text.trim(),
        _passwordController.text,
      );
    } on StateError catch (error) {
      if (mounted) {
        setState(() {
          _signInError = error.message.toString();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _signInError = 'Could not sign in. Check your details and try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
        });
      }
    }
  }

  void _togglePasswordVisibility() {
    setState(() {
      _hidePassword = !_hidePassword;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isSmallPhone = screenWidth < 360;

    return Scaffold(
      body: SafeArea(
        child: ResponsivePage(
          maxWidth: 480,
          topPadding: isSmallPhone ? 20 : 28,
          bottomPadding: 24,
          centerVertically: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Image.asset(
                  'assets/images/mindcare_logo.png',
                  width: 150,
                  height: 68,
                  fit: BoxFit.contain,
                  semanticLabel: 'MindCare',
                ),
              ),
              SizedBox(height: isSmallPhone ? 24 : 36),
              const PageHeader(
                label: 'COUNSELLOR PORTAL',
                title: 'Welcome back',
                subtitle: 'A safe space for those who make\nspace for others.',
              ),
              const SizedBox(height: 24),
              const _WelcomeBannerCard(),
              const SizedBox(height: 20),
              _buildFormCard(isSmallPhone),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormCard(bool isSmallPhone) {
    IconData toggleIcon = Icons.visibility_off_outlined;
    String toggleTooltip = 'Show password';
    if (!_hidePassword) {
      toggleIcon = Icons.visibility_outlined;
      toggleTooltip = 'Hide password';
    }

    final sidePadding = isSmallPhone ? 16.0 : 20.0;

    return Container(
      padding: EdgeInsets.fromLTRB(sidePadding, 22, sidePadding, 26),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'UNIVERSITY EMAIL',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _emailController,
              enabled: !_isSigningIn,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              validator: _validateEmail,
              decoration: const InputDecoration(
                hintText: 'counsellor@university.ac.lk',
                prefixIcon: Icon(Icons.mail_outline),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'PASSWORD',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _passwordController,
              enabled: !_isSigningIn,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _handleSignIn(),
              validator: _validatePassword,
              decoration: InputDecoration(
                hintText: '••••••••',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  onPressed: _isSigningIn ? null : _togglePasswordVisibility,
                  tooltip: toggleTooltip,
                  icon: Icon(toggleIcon, color: AppColors.textMuted),
                ),
              ),
            ),
            const SizedBox(height: 28),
            if (_signInError != null) ...[
              Text(
                _signInError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 16),
            ],
            PillButton(
              text: _isSigningIn ? 'Signing in...' : 'Sign in',
              height: 54,
              onPressed: _isSigningIn ? null : _handleSignIn,
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeBannerCard extends StatelessWidget {
  const _WelcomeBannerCard();

  Widget _buildAvatarBadge(double outerSize, double innerSize) {
    return SizedBox(
      width: outerSize + 4,
      height: outerSize + 4,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: outerSize,
            height: outerSize,
            decoration: const BoxDecoration(
              color: AppColors.softBlue,
              shape: BoxShape.circle,
            ),
          ),
          CodeAvatar(
            code: MockCounsellorData.profileInitials,
            backgroundColor: AppColors.surface,
            size: innerSize,
            fontSize: 13,
          ),
          const Positioned(
            bottom: 0,
            child: Icon(
              Icons.favorite_border,
              color: AppColors.primaryBlue,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isVeryNarrow = constraints.maxWidth < 290;
        final isCompact = constraints.maxWidth < 330;

        final textBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusBadge(
              text: 'CARE WITH CONFIDENCE',
              backgroundColor: AppColors.surface,
              textColor: AppColors.textDark,
              horizontalPadding: isCompact ? 10 : 14,
              verticalPadding: 8,
              fontSize: 10,
            ),
            SizedBox(height: isCompact ? 14 : 18),
            Text(
              'Your presence\nmatters.',
              style: TextStyle(
                color: AppColors.textDark,
                fontSize: isCompact ? 19 : 21,
                fontWeight: FontWeight.bold,
                height: 1.3,
              ),
            ),
          ],
        );

        final outerSize = isCompact ? 76.0 : 92.0;
        final innerSize = isCompact ? 40.0 : 46.0;

        return Container(
          padding: EdgeInsets.all(isCompact ? 16 : 18),
          decoration: BoxDecoration(
            color: AppColors.orange,
            borderRadius: BorderRadius.circular(24),
          ),
          child: isVeryNarrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    textBlock,
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _buildAvatarBadge(outerSize, innerSize),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: textBlock),
                    const SizedBox(width: 12),
                    _buildAvatarBadge(outerSize, innerSize),
                  ],
                ),
        );
      },
    );
  }
}
