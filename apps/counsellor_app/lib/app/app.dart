import 'package:flutter/material.dart';

import 'di.dart';
import 'router.dart';
import 'theme.dart';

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
      theme: AppTheme.light(),
      initialRoute: CounsellorRouter.login,
      routes: CounsellorRouter.buildRoutes(),
    );
  }
}
