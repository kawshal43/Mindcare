import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:mindcare_data/mindcare_data.dart';

import 'app/admin_app.dart';
import 'features/auth/admin_auth.dart';
import 'features/users/admin_user_directory.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const useEmulators = FirebaseConnection.useEmulators;
  if (useEmulators) {
    await FirebaseConnection.initialize();
  } else {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  final app = useEmulators ? FirebaseConnection.app : Firebase.app();
  final firebaseAuth = FirebaseAuth.instanceFor(app: app);
  final firestore = FirebaseFirestore.instanceFor(app: app);
  firestore.settings = const Settings(persistenceEnabled: false);
  final notificationFunctions =
      FirebaseFunctions.instanceFor(app: app, region: 'us-central1');
  final functions =
      FirebaseFunctions.instanceFor(app: app, region: 'asia-south1');
  if (useEmulators) {
    const host = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
    functions.useFunctionsEmulator(host.isEmpty ? '127.0.0.1' : host, 5001);
    notificationFunctions.useFunctionsEmulator(
        host.isEmpty ? '127.0.0.1' : host, 5001);
  }

  final directory = AdminUserDirectory(firestore);
  runApp(MindCareAdminApp(
    auth: AdminAuth(firebaseAuth),
    notifications:
        MindCareAdminNotifications(firestore: firestore, auth: firebaseAuth),
    push: MindCarePush(
        auth: firebaseAuth,
        functions: notificationFunctions,
        useEmulators: useEmulators,
        adminAudience: true),
    useEmulators: useEmulators,
    projectId: app.options.projectId,
    loadUsers: directory.loadUsers,
    watchActivity: directory.watchActivity,
    watchResources: directory.watchResources,
    saveResource: directory.saveResource,
    deleteResource: directory.deleteResource,
    createCounsellor: (fullName, email, password) async {
      final result = await functions.httpsCallable('createCounsellor').call({
        'fullName': fullName,
        'email': email,
        'password': password,
      });
      return (result.data as Map)['created'] as bool;
    },
    setAccountStatus: (uid, status) async {
      await functions.httpsCallable('setAccountStatus').call({
        'uid': uid,
        'status': status.name,
      });
    },
  ));
}
