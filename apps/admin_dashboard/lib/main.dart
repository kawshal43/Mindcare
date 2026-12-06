import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app/admin_app.dart';
import 'features/auth/admin_auth.dart';
import 'features/users/admin_user_directory.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(MindCareAdminApp(
    auth: AdminAuth(FirebaseAuth.instance),
    loadUsers: AdminUserDirectory(FirebaseFirestore.instance).loadUsers,
  ));
}
