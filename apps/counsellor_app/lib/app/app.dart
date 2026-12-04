import 'package:flutter/material.dart';

import 'di.dart';
import 'router.dart';

/// Root widget placeholder for the MindCare counsellor application.
///
/// Replace the temporary theme and landing page with design tokens from
/// `mindcare_ui` and screens aligned with Figma once implementation begins.
class MindCareCounsellorApp extends StatelessWidget {
  const MindCareCounsellorApp({
    super.key,
    this.dependencies = const CounsellorDependencies(),
  });

  final CounsellorDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindCare Counsellor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true),
      initialRoute: CounsellorRouter.initial,
      routes: CounsellorRouter.buildRoutes(
        homeBuilder: (_) => const CounsellorPlaceholderPage(),
      ),
    );
  }
}

/// Temporary landing page for the initial counsellor application scaffold.
class CounsellorPlaceholderPage extends StatelessWidget {
  const CounsellorPlaceholderPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MindCare Counsellor')),
      body: const Center(
        child: Text('Counsellor application scaffold'),
      ),
    );
  }
}
