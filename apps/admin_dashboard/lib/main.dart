import 'package:flutter/material.dart';

void main() {
  runApp(const MindCareAdminApp());
}

/// Temporary entry point for the MindCare administrator web dashboard.
class MindCareAdminApp extends StatelessWidget {
  const MindCareAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindCare Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true),
      home: const AdminPlaceholderPage(),
    );
  }
}

/// Temporary landing page for the initial administrator dashboard scaffold.
class AdminPlaceholderPage extends StatelessWidget {
  const AdminPlaceholderPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MindCare Admin')),
      body: const Center(
        child: Text('Admin dashboard scaffold'),
      ),
    );
  }
}
