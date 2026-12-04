import 'package:flutter/material.dart';
import 'features/onboarding/welcome_screen.dart';

void main() {
  runApp(const MindCareApp());
}

/// Temporary entry point for the MindCare student-support application.
/// Screens, services, and data sources can be added as the project evolves.
class MindCareApp extends StatelessWidget {
  const MindCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindCare',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Afacad',
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const WelcomeScreen(),
    );
  }
}

/// A deliberately empty landing screen for the initial project scaffold.
class PlaceholderHomePage extends StatelessWidget {
  const PlaceholderHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MindCare')),
      body: const Center(
        child: Text('University mental health support'),
      ),
    );
  }
}
