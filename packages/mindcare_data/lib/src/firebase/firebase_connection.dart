import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseConnection {
  static const useEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: true,
  );

  static String get appName => useEmulators ? 'mindcare-demo' : '[DEFAULT]';
  static FirebaseApp get app => Firebase.app(appName);
  static FirebaseAuth get auth => FirebaseAuth.instanceFor(app: app);
  static FirebaseFirestore get firestore =>
      FirebaseFirestore.instanceFor(app: app);
  static FirebaseFunctions get functions =>
      FirebaseFunctions.instanceFor(app: app);

  static Future<void> initialize() async {
    const configuredHost = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
    var host = configuredHost;
    if (host.isEmpty) {
      host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? '10.0.2.2'
          : '127.0.0.1';
    }

    if (useEmulators) {
      if (!Firebase.apps.any((existingApp) => existingApp.name == appName)) {
        await Firebase.initializeApp(
            name: appName, demoProjectId: 'demo-mindcare');
      }
    } else {
      const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
      const appId = String.fromEnvironment('FIREBASE_APP_ID');
      const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
      const senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
      if (apiKey.isEmpty ||
          appId.isEmpty ||
          projectId.isEmpty ||
          senderId.isEmpty) {
        throw StateError(
            'Provide this app\'s Firebase configuration before running live.');
      }
      const options = FirebaseOptions(
        apiKey: apiKey,
        appId: appId,
        messagingSenderId: senderId,
        projectId: projectId,
        authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
        storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
      );
      await Firebase.initializeApp(options: options);
    }

    // Keep private records out of persistent shared-device caches.
    firestore.settings = const Settings(persistenceEnabled: false);
    if (useEmulators) {
      await auth.useAuthEmulator(host, 9099);
      firestore.useFirestoreEmulator(host, 8080);
      functions.useFunctionsEmulator(host, 5001);
    }
  }
}
