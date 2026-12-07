import 'package:flutter/material.dart';
import 'package:mindcare_data/mindcare_data.dart';

import 'app/app.dart';
import 'app/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CounsellorStartup());
}

Future<MindCareAuth> _connect() async {
  await FirebaseConnection.initialize();
  return MindCareAuth();
}

class CounsellorStartup extends StatefulWidget {
  const CounsellorStartup({super.key, this.connect, this.messaging, this.push});

  final Future<MindCareAuth> Function()? connect;
  final MindCareMessaging? messaging;
  final MindCarePush? push;

  @override
  State<CounsellorStartup> createState() => _CounsellorStartupState();
}

class _CounsellorStartupState extends State<CounsellorStartup> {
  late Future<MindCareAuth> _connection;
  MindCareMessaging? _messaging;
  MindCarePush? _push;

  Future<MindCareAuth> _initialize() async {
    final auth = await (widget.connect ?? _connect)();
    _messaging = widget.messaging;
    _push = widget.push;
    if (widget.connect == null && _messaging == null) {
      _messaging = MindCareMessaging();
    }
    if (widget.connect == null && _push == null) {
      _push = MindCarePush();
    }
    return auth;
  }

  @override
  void initState() {
    super.initState();
    _connection = _initialize();
  }

  void _retry() {
    setState(() {
      _connection = _initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MindCareAuth>(
      future: _connection,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError &&
            snapshot.data != null) {
          return MindCareCounsellorApp(
              auth: snapshot.data!, messaging: _messaging, push: _push);
        }
        return MaterialApp(
          title: 'MindCare Counsellor',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: Scaffold(
            body: SafeArea(
              child: Center(
                child: snapshot.connectionState == ConnectionState.done &&
                        snapshot.hasError
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'MindCare could not start. Please try again.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton(
                              onPressed: _retry,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          ),
        );
      },
    );
  }
}
