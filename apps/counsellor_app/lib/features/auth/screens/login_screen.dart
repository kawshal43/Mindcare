import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../shared/mock_data.dart';
import '../../../shared/widgets/code_avatar.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/pill_button.dart';
import '../../../shared/widgets/responsive_page.dart';
import '../../../shared/widgets/status_badge.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSignInSuccess});

  final VoidCallback onSignInSuccess;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _hidePassword = true;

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

  void _handleSignIn() {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    // Mock login until Firebase Auth is added. Do not print user credentials.
    widget.onSignInSuccess();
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
              const _MindCareLogo(),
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
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _handleSignIn(),
              validator: _validatePassword,
              decoration: InputDecoration(
                hintText: '••••••••',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  onPressed: _togglePasswordVisibility,
                  tooltip: toggleTooltip,
                  icon: Icon(toggleIcon, color: AppColors.textMuted),
                ),
              ),
            ),
            const SizedBox(height: 28),
            PillButton(text: 'Sign in', height: 54, onPressed: _handleSignIn),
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

class _MindCareLogo extends StatelessWidget {
  const _MindCareLogo();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(
          width: 44,
          height: 36,
          child: CustomPaint(painter: _HeartLogoPainter()),
        ),
        const SizedBox(width: 8),
        RichText(
          text: const TextSpan(
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.2,
            ),
            children: [
              TextSpan(
                text: 'Mind',
                style: TextStyle(color: AppColors.textDark),
              ),
              TextSpan(
                text: 'Care',
                style: TextStyle(color: AppColors.primaryBlue),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Temporary drawn logo until the image asset is exported from Figma.
class _HeartLogoPainter extends CustomPainter {
  const _HeartLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final centerY = size.height / 2 + 1;
    final lobeWidth = size.width * 0.44;
    final lobeLength = size.height * 0.92;
    final capsuleRadius = Radius.circular(lobeWidth / 2);

    canvas.save();
    canvas.translate(centerX + 4, centerY - 2);
    canvas.rotate(math.pi / 4);
    final pinkRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
          center: Offset.zero, width: lobeWidth, height: lobeLength),
      capsuleRadius,
    );
    canvas.drawRRect(pinkRect, Paint()..color = AppColors.logoPink);
    canvas.restore();

    canvas.save();
    canvas.translate(centerX - 3, centerY + 1);
    canvas.rotate(-math.pi / 4);
    final blueRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
          center: Offset.zero, width: lobeWidth, height: lobeLength),
      capsuleRadius,
    );
    canvas.drawRRect(blueRect, Paint()..color = AppColors.primaryBlue);
    canvas.restore();

    final smilePaint = Paint()
      ..color = AppColors.surface
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    final smileRect = Rect.fromCenter(
      center: Offset(centerX, centerY + 2),
      width: 13,
      height: 11,
    );
    canvas.drawArc(smileRect, 0.2, math.pi - 0.4, false, smilePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
