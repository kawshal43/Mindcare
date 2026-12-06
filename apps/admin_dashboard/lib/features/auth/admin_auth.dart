import 'package:firebase_auth/firebase_auth.dart';

class AdminAuth {
  AdminAuth(this._firebaseAuth);

  final FirebaseAuth _firebaseAuth;

  late final Stream<String?> adminEmailChanges =
      _firebaseAuth.idTokenChanges().asyncMap(_adminEmail);

  Future<String?> _adminEmail(User? user) async {
    if (user == null) {
      return null;
    }

    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] == true &&
        _firebaseAuth.currentUser?.uid == user.uid) {
      return user.email;
    }
    return null;
  }

  Future<void> signIn(String email, String password) async {
    final credentials = await _firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    try {
      if (await _adminEmail(credentials.user) == null) {
        throw FirebaseAuthException(code: 'admin-access-required');
      }
    } catch (_) {
      await signOut();
      rethrow;
    }
  }

  Future<void> signOut() => _firebaseAuth.signOut();
}
