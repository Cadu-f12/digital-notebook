sealed class AuthenticationState {
  const AuthenticationState();

  String? get uid => null;
}

final class AuthenticationInitialState extends AuthenticationState {
  const AuthenticationInitialState();
}

final class AuthenticationPendingState extends AuthenticationState {
  const AuthenticationPendingState({required this.uid}) : assert(uid != '');

  @override
  final String uid;
}

final class AuthenticationDeniedState extends AuthenticationState {
  const AuthenticationDeniedState({required this.uid}) : assert(uid != '');

  @override
  final String uid;
}

final class AuthenticationFirstAccessOfflineState extends AuthenticationState {
  const AuthenticationFirstAccessOfflineState();
}

final class AuthenticationAuthorizedState extends AuthenticationState {
  const AuthenticationAuthorizedState({
    required this.uid,
    required this.employeeId,
  });

  @override
  final String uid;
  final String employeeId;
}

final class AuthenticationVerificationFailedState extends AuthenticationState {
  const AuthenticationVerificationFailedState({this.uid});

  @override
  final String? uid;
}
