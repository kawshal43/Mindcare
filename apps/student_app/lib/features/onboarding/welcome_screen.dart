import 'package:flutter/material.dart';
import 'package:mindcare_data/mindcare_data.dart';
import '../auth/student_login_screen.dart';
import '../auth/student_registration_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.auth});

  final MindCareAuth? auth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, constraints) {
          return Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
                child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 16, 28, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Image.asset('assets/images/mindcare_logo.png',
                            width: 175,
                            height: 63,
                            fit: BoxFit.contain,
                            alignment: Alignment.centerLeft),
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
                                fontSize: 14,
                                height: 1.7,
                                color: Color(0xFF7C8798)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 220),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            bottom: -30,
                            child: Image.asset(
                                'assets/images/welcome_image.png',
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter),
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
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(32)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context)
                                  .push(MaterialPageRoute<void>(
                                builder: (context) =>
                                    StudentRegistrationScreen(auth: auth),
                              ));
                            },
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size.fromHeight(56),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 16),
                              elevation: 0,
                              backgroundColor: const Color(0xFF1469FF),
                              foregroundColor: Colors.white,
                              shape: const StadiumBorder(),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                    child: Text('Get Started',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600))),
                                SizedBox(width: 10),
                                Icon(Icons.arrow_forward, size: 18),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text('Already have an account?',
                                style: TextStyle(
                                    fontSize: 12, color: Color(0xFF7C8798))),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context)
                                    .push(MaterialPageRoute<void>(
                                  builder: (context) =>
                                      StudentLoginScreen(auth: auth),
                                ));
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
              )),
            )),
          ));
        }),
      ),
    );
  }
}
