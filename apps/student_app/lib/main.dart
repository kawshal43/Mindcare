import 'package:flutter/material.dart';
import 'package:mindcare_data/mindcare_data.dart';

import 'features/auth/student_auth_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StudentStartup());
}

class MindCareApp extends StatelessWidget {
  const MindCareApp(
      {super.key, this.auth, this.messaging, this.onRetryConnection});

  final MindCareAuth? auth;
  final MindCareMessaging? messaging;
  final VoidCallback? onRetryConnection;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindCare',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Inter',
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: StudentAuthGate(
          auth: auth,
          messaging: messaging,
          onRetryConnection: onRetryConnection),
    );
  }
}

class _StudentStartup extends StatefulWidget {
  const _StudentStartup();

  @override
  State<_StudentStartup> createState() => _StudentStartupState();
}

class _StudentStartupState extends State<_StudentStartup> {
  late Future<MindCareAuth> _connection = _connect();
  MindCareMessaging? _messaging;

  Future<MindCareAuth> _connect() async {
    await FirebaseConnection.initialize();
    _messaging = MindCareMessaging();
    return MindCareAuth();
  }

  void _retry() {
    setState(() => _connection = _connect());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MindCareAuth>(
      future: _connection,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const MaterialApp(
            home: Scaffold(body: Center(child: CircularProgressIndicator())),
          );
        }
        return MindCareApp(
          auth: snapshot.data,
          messaging: snapshot.hasData ? _messaging : null,
          onRetryConnection: _retry,
        );
      },
    );
  }
}
