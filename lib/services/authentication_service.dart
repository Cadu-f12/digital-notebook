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
    required AuthRepository authRepository,
    required AuthorizationRepository authorizationRepository,
  }) : _authRepository = authRepository,
       _authorizationRepository = authorizationRepository;

  final AuthRepository _authRepository;
  final AuthorizationRepository _authorizationRepository;
  final Set<String> _previouslyApprovedUids = {};

  Future<String> getOrCreateAnonymousUid() =>
      _authRepository.getOrCreateAnonymousUid();

  Future<AuthorizationResult> verifyAuthorization(String uid) async {
    final record = await _authorizationRepository.findByUid(uid);
    if (record == null) {
      return _previouslyApprovedUids.contains(uid)
          ? const AuthorizationDenied()
          : const AuthorizationPending();
    }

    final employeeId = record.employeeId;
    if (!record.enabled ||
        employeeId == null ||
        !await _authorizationRepository.isEmployeeActive(employeeId)) {
      return const AuthorizationDenied();
    }

    _previouslyApprovedUids.add(uid);
    return AuthorizationApproved(employeeId);
  }
}
