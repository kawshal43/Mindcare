import 'package:flutter/material.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 16, 28, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.asset('assets/images/mindcare_logo.png',
                      width: 175, height: 63, fit: BoxFit.contain),
                  const SizedBox(height: 20),
                  const Text('Your Mind,',
                      style: TextStyle(
                          fontSize: 34,
                          height: 1.3,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF14223B))),
                  const Text('Our Priority',
                      style: TextStyle(
                          fontSize: 34,
                          height: 1.3,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1469FF))),
                  const SizedBox(height: 18),
                  const SizedBox(
                    width: 270,
                    child: Text(
                      'Track your mood, chat anonymously '
                      'with counsellors, and get support '
                      'when you need it.',
                      style: TextStyle(
                          fontSize: 14, height: 1.7, color: Color(0xFF7C8798)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    bottom: -30,
                    child: Image.asset('assets/images/welcome_image.png',
                        fit: BoxFit.cover, alignment: Alignment.topCenter),
                  ),
                  // This rounded edge joins the photo to the button panel.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      height: 28,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(32)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () {
                        // Registration navigation will be added later.
                      },
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: const Color(0xFF1469FF),
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Get Started',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                          SizedBox(width: 10),
                          Icon(Icons.arrow_forward, size: 18),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Already have an account?',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFF7C8798))),
                      TextButton(
                        onPressed: () {
                          // Login navigation will be added later.
                        },
                        child: const Text('Log in',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1469FF))),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
