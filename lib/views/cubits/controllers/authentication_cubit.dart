import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../models/authentication_unavailable_exception.dart';
import '../../../services/authentication_service.dart';
import '../states/authentication_states.dart';

class AuthenticationCubit extends Cubit<AuthenticationState> {
  AuthenticationCubit(this._service) : super(const AuthenticationInitialState());

  final AuthenticationService _service;
  Future<void>? _verification;

  Future<void> initialize() => verifyAuthorization();

  Future<void> verifyAuthorization() {
    if (isClosed) return Future<void>.value();
    return _verification ??= _verify().whenComplete(() {
      _verification = null;
    });
  }

  Future<void> _verify() async {
    String? uid;
    try {
      uid = await _service.getOrCreateAnonymousUid();
      if (isClosed) return;

      final result = await _service.verifyAuthorization(uid);
      if (isClosed) return;

      emit(switch (result) {
        AuthorizationPending() => AuthenticationPendingState(uid: uid),
        AuthorizationDenied() => AuthenticationDeniedState(uid: uid),
        AuthorizationApproved(:final employeeId) =>
          AuthenticationAuthorizedState(uid: uid, employeeId: employeeId),
      });
    } on AuthenticationUnavailableException {
      if (isClosed) return;

      if (uid == null) {
        emit(const AuthenticationFirstAccessOfflineState());
      } else if (state.uid != uid) {
        emit(AuthenticationVerificationFailedState(uid: uid));
      }
    } catch (error, stackTrace) {
      if (isClosed) return;
      addError(error, stackTrace);
      emit(AuthenticationVerificationFailedState(uid: uid));
    }
  }
}
