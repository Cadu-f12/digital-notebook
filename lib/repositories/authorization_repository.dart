import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/authentication_unavailable_exception.dart';
import '../models/authorization_record.dart';

abstract interface class AuthorizationRepository {
  Future<AuthorizationRecord?> findByUid(String uid);

  Future<bool> isEmployeeActive(String employeeId);
}

class FirestoreAuthorizationRepository implements AuthorizationRepository {
  FirestoreAuthorizationRepository(this._firestore);

  static const collectionName = 'authorized_users';
  static const _employeesCollectionName = 'employees';
  static const _server = GetOptions(source: Source.server);

  final FirebaseFirestore _firestore;

  @override
  Future<AuthorizationRecord?> findByUid(String uid) async {
    try {
      final snapshot = await _firestore
          .collection(collectionName)
          .doc(uid)
          .get(_server);
      final data = snapshot.data();
      if (data == null) return null;

      final employeeRef = data['employeeRef'];
      final employeeId =
          employeeRef is DocumentReference<Object?> &&
              employeeRef.firestore == _firestore &&
              employeeRef.parent.path == _employeesCollectionName
          ? employeeRef.id
          : null;
      return AuthorizationRecord(
        enabled: data['enabled'] == true,
        employeeId: employeeId,
      );
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        return const AuthorizationRecord(enabled: false);
      }
      _handleReadError(error);
      rethrow;
    }
  }

  @override
  Future<bool> isEmployeeActive(String employeeId) async {
    try {
      final snapshot = await _firestore
          .collection(_employeesCollectionName)
          .doc(employeeId)
          .get(_server);
      return snapshot.data()?['active'] == true;
    } on FirebaseException catch (error) {
      // The rules deny this read when the authorization or link is invalid.
      if (error.code == 'permission-denied') return false;
      _handleReadError(error);
      rethrow;
    }
  }

  void _handleReadError(FirebaseException error) {
    if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
      throw const AuthenticationUnavailableException();
    }
  }
}
