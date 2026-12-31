import '../models/authentication_unavailable_exception.dart';
import '../repositories/approval_preferences.dart';
import '../repositories/auth_repository.dart';
import '../repositories/authorization_repository.dart';

sealed class AuthorizationResult {
  const AuthorizationResult();
}

final class AuthorizationPending extends AuthorizationResult {
  const AuthorizationPending();
}

final class AuthorizationDenied extends AuthorizationResult {
  const AuthorizationDenied();
}

final class AuthorizationApproved extends AuthorizationResult {
  const AuthorizationApproved(this.employeeId);

  final String employeeId;
}

class AuthenticationService {
  AuthenticationService({
    required this._authRepository,
    required this._authorizationRepository,
    this._approvals,
  });

  final AuthRepository _authRepository;
  final AuthorizationRepository _authorizationRepository;
  final ApprovalPreferences? _approvals;
  final Map<String, String> _confirmed = {};

  Future<String> getOrCreateAnonymousUid() =>
      _authRepository.getOrCreateAnonymousUid();

  Stream<void>? watchRevalidation(String uid, String employeeId) {
    final repository = _authorizationRepository;
    return repository is AuthorizationMonitor
        ? (repository as AuthorizationMonitor).watchRevalidation(
            uid,
            employeeId,
          )
        : null;
  }

  Future<AuthorizationResult> verifyAuthorization(String uid) async {
    final last = _confirmed[uid] ?? await _readApproval(uid);
    try {
      final record = await _authorizationRepository.findByUid(uid);
      if (record == null && last == null) return const AuthorizationPending();

      final employeeId = record?.employeeId;
      if (record?.enabled != true ||
          employeeId == null ||
          !await _authorizationRepository.isEmployeeActive(employeeId)) {
        if (last != null) await _saveApproval(uid, '');
        return const AuthorizationDenied();
      }
      if (employeeId != last) await _saveApproval(uid, employeeId);
      return AuthorizationApproved(employeeId);
    } on AuthenticationUnavailableException {
      if (last == null) rethrow;
      return last.isEmpty
          ? const AuthorizationDenied()
          : AuthorizationApproved(last);
    }
  }

  Future<String?> _readApproval(String uid) async {
    try {
      return await _approvals?.read(uid);
    } on Exception {
      return null;
    }
  }

  Future<void> _saveApproval(String uid, String employeeId) async {
    _confirmed[uid] = employeeId;
    try {
      await _approvals?.save(uid, employeeId);
    } on Exception {
      // The online decision still applies to the current session.
    }
  }
}
