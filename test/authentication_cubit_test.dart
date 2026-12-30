import 'dart:async';

import 'package:digital_notebook/models/authentication_unavailable_exception.dart';
import 'package:digital_notebook/models/authorization_record.dart';
import 'package:digital_notebook/repositories/auth_repository.dart';
import 'package:digital_notebook/repositories/authorization_repository.dart';
import 'package:digital_notebook/services/authentication_service.dart';
import 'package:digital_notebook/views/cubits/controllers/authentication_cubit.dart';
import 'package:digital_notebook/views/cubits/states/authentication_states.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _TestAuthRepository authRepository;
  late _TestAuthorizationRepository authorizationRepository;
  late AuthenticationCubit cubit;

  setUp(() {
    authRepository = _TestAuthRepository();
    authorizationRepository = _TestAuthorizationRepository();
    cubit = AuthenticationCubit(
      AuthenticationService(
        authRepository: authRepository,
        authorizationRepository: authorizationRepository,
      ),
    );
    addTearDown(cubit.close);
  });

  test('A UID without an authorization record awaits approval', () async {
    await cubit.initialize();

    expect(cubit.state, isA<AuthenticationPendingState>());
    expect(cubit.state.uid, 'test-uid');
  });

  test('A disabled authorization denies access', () async {
    authorizationRepository.record = const AuthorizationRecord(
      enabled: false,
      employeeId: 'test-employee',
    );

    await cubit.verifyAuthorization();

    expect(cubit.state, isA<AuthenticationDeniedState>());
    expect(cubit.state.uid, 'test-uid');
    expect(authorizationRepository.checkedEmployeeId, isNull);
  });

  test('An enabled authorization requires a linked active employee', () async {
    authorizationRepository.record = const AuthorizationRecord(enabled: true);
    await cubit.verifyAuthorization();
    expect(cubit.state, isA<AuthenticationDeniedState>());
    expect(authorizationRepository.checkedEmployeeId, isNull);

    authorizationRepository.record = const AuthorizationRecord(
      enabled: true,
      employeeId: 'test-employee',
    );
    await cubit.verifyAuthorization();
    expect(cubit.state, isA<AuthenticationDeniedState>());
    expect(authorizationRepository.checkedEmployeeId, 'test-employee');

    authorizationRepository.employeeActive = true;
    await cubit.verifyAuthorization();
    expect(
      cubit.state,
      isA<AuthenticationAuthorizedState>()
          .having((state) => state.uid, 'UID', 'test-uid')
          .having((state) => state.employeeId, 'employee ID', 'test-employee'),
    );
  });

  test('Deletion revokes approval for the same UID', () async {
    authorizationRepository
      ..record = const AuthorizationRecord(
        enabled: true,
        employeeId: 'test-employee',
      )
      ..employeeActive = true;
    await cubit.initialize();
    expect(cubit.state, isA<AuthenticationAuthorizedState>());

    authorizationRepository.record = null;
    await cubit.verifyAuthorization();
    expect(cubit.state, isA<AuthenticationDeniedState>());

    authRepository.uid = 'another-uid';
    await cubit.verifyAuthorization();
    expect(cubit.state, isA<AuthenticationPendingState>());
    expect(cubit.state.uid, 'another-uid');
  });

  test(
    'A network failure preserves the last verified outcome for the UID',
    () async {
      authorizationRepository
        ..record = const AuthorizationRecord(
          enabled: true,
          employeeId: 'test-employee',
        )
        ..employeeActive = true;
      await cubit.initialize();
      final approved = cubit.state;

      authorizationRepository.offline = true;
      await cubit.verifyAuthorization();
      expect(cubit.state, same(approved));

      authorizationRepository
        ..offline = false
        ..employeeActive = false;
      await cubit.verifyAuthorization();
      final denied = cubit.state;
      expect(denied, isA<AuthenticationDeniedState>());

      authorizationRepository.offline = true;
      await cubit.verifyAuthorization();
      expect(cubit.state, same(denied));

      authRepository.uid = 'another-uid';
      await cubit.verifyAuthorization();
      expect(cubit.state, isA<AuthenticationVerificationFailedState>());
      expect(cubit.state.uid, 'another-uid');
    },
  );

  test('First access offline can retry once the session is available', () async {
    authRepository.offline = true;
    await cubit.initialize();
    expect(cubit.state, isA<AuthenticationFirstAccessOfflineState>());
    expect(cubit.state.uid, isNull);

    authRepository.offline = false;
    await cubit.verifyAuthorization();
    expect(cubit.state, isA<AuthenticationPendingState>());
  });

  test('Concurrent requests share one verification', () async {
    final lookup = Completer<AuthorizationRecord?>();
    authorizationRepository.lookup = lookup;

    final initial = cubit.initialize();
    final retry = cubit.verifyAuthorization();
    expect(retry, same(initial));

    lookup.complete(null);
    await retry;
    expect(authRepository.callCount, 1);
    expect(cubit.state, isA<AuthenticationPendingState>());
  });
}

class _TestAuthRepository implements AuthRepository {
  String uid = 'test-uid';
  bool offline = false;
  int callCount = 0;

  @override
  Future<String> getOrCreateAnonymousUid() async {
    callCount++;
    if (offline) throw const AuthenticationUnavailableException();
    return uid;
  }
}

class _TestAuthorizationRepository implements AuthorizationRepository {
  AuthorizationRecord? record;
  Completer<AuthorizationRecord?>? lookup;
  bool offline = false;
  bool employeeActive = false;
  String? checkedEmployeeId;

  @override
  Future<AuthorizationRecord?> findByUid(String uid) async {
    if (offline) throw const AuthenticationUnavailableException();
    final pendingLookup = lookup;
    return pendingLookup == null ? record : await pendingLookup.future;
  }

  @override
  Future<bool> isEmployeeActive(String employeeId) async {
    checkedEmployeeId = employeeId;
    return employeeActive;
  }
}
