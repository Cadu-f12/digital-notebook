import 'package:firebase_auth/firebase_auth.dart';

import '../models/authentication_unavailable_exception.dart';

abstract interface class AuthRepository {
  Future<String> getOrCreateAnonymousUid();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth);

  final FirebaseAuth _auth;

  @override
  Future<String> getOrCreateAnonymousUid() async {
    try {
      final restoredUser = await _auth.authStateChanges().first;
      final user = restoredUser ?? (await _auth.signInAnonymously()).user;
      if (user == null || !user.isAnonymous) {
        throw StateError('An anonymous Firebase session is required.');
      }
      return user.uid;
    } on FirebaseAuthException catch (error) {
      if (error.code == 'network-request-failed') {
        throw const AuthenticationUnavailableException();
      }
      rethrow;
    }
  }
}
