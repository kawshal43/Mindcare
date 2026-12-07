import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:mindcare_data/mindcare_data.dart';

import 'features/auth/student_auth_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StudentStartup());
}

class MindCareApp extends StatelessWidget {
  const MindCareApp(
      {super.key,
      this.auth,
      this.messaging,
      this.push,
      this.wellbeing,
      this.onRetryConnection});

  final MindCareAuth? auth;
  final MindCareMessaging? messaging;
  final MindCarePush? push;
  final StudentWellbeing? wellbeing;
  final VoidCallback? onRetryConnection;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindCare',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final app = child ?? const SizedBox.shrink();
        if (kIsWeb && FirebaseConnection.useEmulators) {
          return Padding(
              padding: const EdgeInsets.only(bottom: 64), child: app);
        }
        return app;
      },
      theme: ThemeData(
        fontFamily: 'Inter',
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: StudentAuthGate(
          auth: auth,
          messaging: messaging,
          push: push,
          wellbeing: wellbeing,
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
  MindCarePush? _push;
  StudentWellbeing? _wellbeing;

  Future<MindCareAuth> _connect() async {
    await FirebaseConnection.initialize();
    _messaging = MindCareMessaging();
    _push = MindCarePush();
    _wellbeing = StudentWellbeing();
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
          push: snapshot.hasData ? _push : null,
          wellbeing: snapshot.hasData ? _wellbeing : null,
          onRetryConnection: _retry,
        );
      },
    );
  }
}
