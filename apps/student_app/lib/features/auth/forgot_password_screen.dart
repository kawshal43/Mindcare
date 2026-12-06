import 'package:flutter/material.dart';

class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  Widget _illustration() {
    return SizedBox(
      width: 120,
      height: 130,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 116,
            height: 116,
            decoration: const BoxDecoration(
                color: Color(0xFFEAF0FF), shape: BoxShape.circle),
            child: const Icon(Icons.mail_outline_rounded,
                size: 76, color: Color(0xFF1469FF)),
          ),
          const Positioned(
            right: 18,
            top: 26,
            child: CircleAvatar(
              radius: 14,
              backgroundColor: Color(0xFF1469FF),
              child: Icon(Icons.check, color: Colors.white, size: 21),
            ),
          ),
          const Positioned(
            right: 24,
            top: 3,
            child: CircleAvatar(radius: 6, backgroundColor: Colors.white),
          ),
          const Positioned(
            left: 0,
            bottom: 12,
            child: CircleAvatar(radius: 7, backgroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back to sign in',
                      onPressed: () => Navigator.pop(context),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF14223B),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15)),
                      ),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Center(
                        child: Image.asset('assets/images/mindcare_logo.png',
                            width: 150, height: 68, fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 32),
                const Text('ACCOUNT RECOVERY',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1469FF))),
                const SizedBox(height: 18),
                const Text('Forgot password?',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: Color(0xFF14223B))),
                const SizedBox(height: 12),
                const Text(
                    "It happens. Enter your university email and we'll help you sign in again.",
                    style: TextStyle(
                        fontSize: 14, height: 1.7, color: Color(0xFF7C8798))),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFB04F),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: LayoutBuilder(builder: (context, constraints) {
                    final stack = constraints.maxWidth < 275 ||
                        MediaQuery.textScalerOf(context).scale(14) > 20;
                    const copy = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.all(Radius.circular(20))),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            child: Text('PRIVATE & SECURE',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF14223B))),
                          ),
                        ),
                        SizedBox(height: 18),
                        Text('Your way back starts here.',
                            style: TextStyle(
                                fontSize: 22,
                                height: 1.4,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF14223B))),
                      ],
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (stack) ...[
                          copy,
                          Center(child: _illustration()),
                        ] else
                          Row(
                            children: [
                              const Expanded(child: copy),
                              const SizedBox(width: 8),
                              _illustration(),
                            ],
                          ),
                        const SizedBox(height: 12),
                        const Text('One simple, secure step.',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xFF14223B))),
                      ],
                    );
                  }),
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 6),
                        const Text('UNIVERSITY EMAIL',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF7C8798))),
                        const SizedBox(height: 12),
                        TextField(
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          autocorrect: false,
                          style: const TextStyle(
                              fontSize: 14, color: Color(0xFF14223B)),
                          decoration: InputDecoration(
                            hintText: 's43034822@ousl.lk',
                            hintStyle: const TextStyle(
                                fontSize: 14, color: Color(0xFF7C8798)),
                            prefixIcon: const Icon(Icons.mail_outline,
                                color: Color(0xFF7C8798), size: 22),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 16),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18)),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide:
                                  const BorderSide(color: Color(0xFFEBF0FA)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(18),
                              borderSide:
                                  const BorderSide(color: Color(0xFF1469FF)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                            "If this email is registered, we'll send a secure password reset link.",
                            style: TextStyle(
                                fontSize: 12,
                                height: 1.7,
                                color: Color(0xFF7C8798))),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () {
                            FocusScope.of(context).unfocus();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'We couldn?t send a reset link. Please try again later.'),
                              ),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1469FF),
                            minimumSize: const Size.fromHeight(56),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 16),
                          ),
                          child: const Text('Send reset link',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to sign in',
                        style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF1469FF),
                            fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
