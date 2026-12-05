import 'package:flutter/material.dart';

import '../features/auth/screens/login_screen.dart';
import 'counsellor_shell.dart';

abstract final class CounsellorRouter {
  static const String login = '/';
  static const String home = '/home';

  static Map<String, WidgetBuilder> buildRoutes() {
    return <String, WidgetBuilder>{
      login: (context) => LoginScreen(
            onSignInSuccess: () {
              Navigator.pushReplacementNamed(context, home);
            },
          ),
      home: (context) => CounsellorShell(
            onSignOut: () {
              Navigator.pushReplacementNamed(context, login);
            },
          ),
    };
  }
}
