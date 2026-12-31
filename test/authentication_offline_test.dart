import 'dart:async';

import 'package:digital_notebook/models/authentication_unavailable_exception.dart';
import 'package:digital_notebook/models/authorization_record.dart';
import 'package:digital_notebook/repositories/approval_preferences.dart';
import 'package:digital_notebook/repositories/auth_repository.dart';
import 'package:digital_notebook/repositories/authorization_repository.dart';
import 'package:digital_notebook/services/authentication_service.dart';
import 'package:digital_notebook/views/cubits/controllers/authentication_cubit.dart';
import 'package:digital_notebook/views/cubits/states/authentication_states.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Only the previously approved UID can reopen offline after a restart',
    () async {
      final preferences = _Approvals();
      final repository = _Authorization();
      addTearDown(repository.changes.close);
      AuthenticationService newService() => AuthenticationService(
        authRepository: _Auth(),
        authorizationRepository: repository,
        approvals: preferences,
      );
      expect(
        await newService().verifyAuthorization('uid-a'),
        isA<AuthorizationApproved>(),
      );

      repository.online = false;
      expect(
        await newService().verifyAuthorization('uid-a'),
        isA<AuthorizationApproved>(),
      );
      await expectLater(
        newService().verifyAuthorization('uid-b'),
        throwsA(isA<AuthenticationUnavailableException>()),
      );

      repository.online = true;
      repository.approved = false;
      expect(
        await newService().verifyAuthorization('uid-a'),
        isA<AuthorizationDenied>(),
      );
      repository.online = false;
      expect(
        await newService().verifyAuthorization('uid-a'),
        isA<AuthorizationDenied>(),
      );
    },
  );

  test('A server authorization change closes an approved session', () async {
    final repository = _Authorization();
    addTearDown(repository.changes.close);
    final cubit = AuthenticationCubit(
      AuthenticationService(
        authRepository: _Auth(),
        authorizationRepository: repository,
        approvals: _Approvals(),
      ),
    );
    addTearDown(cubit.close);
    await cubit.initialize();
    expect(cubit.state, isA<AuthenticationAuthorizedState>());

    final denied = cubit.stream.firstWhere(
      (state) => state is AuthenticationDeniedState,
    );
    repository.approved = false;
    repository.changes.add(null);
    expect((await denied).uid, 'uid-a');
  });
}

class _Approvals implements ApprovalPreferences {
  final values = <String, String>{};

  @override
  Future<String?> read(String uid) async => values[uid];

  @override
  Future<void> save(String uid, String employeeId) async {
    values[uid] = employeeId;
  }
}

class _Auth implements AuthRepository {
  @override
  Future<String> getOrCreateAnonymousUid() async => 'uid-a';
}

class _Authorization implements AuthorizationRepository, AuthorizationMonitor {
  final changes = StreamController<void>.broadcast();
  bool online = true;
  bool approved = true;

  @override
  Future<AuthorizationRecord?> findByUid(String uid) async {
    if (!online) throw const AuthenticationUnavailableException();
    return approved
        ? const AuthorizationRecord(enabled: true, employeeId: 'seller')
        : null;
  }

  @override
  Future<bool> isEmployeeActive(String employeeId) async => true;

  @override
  Stream<void> watchRevalidation(String uid, String employeeId) =>
      changes.stream;
}
