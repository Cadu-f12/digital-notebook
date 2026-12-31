import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../models/authentication_unavailable_exception.dart';
import '../../../services/authentication_service.dart';
import '../states/authentication_states.dart';

class AuthenticationCubit extends Cubit<AuthenticationState> {
  AuthenticationCubit(this._service)
    : super(const AuthenticationInitialState());

  final AuthenticationService _service;
  Future<void>? _verification;
  StreamSubscription<void>? _monitor;
  (String, String)? _monitoredApproval;
  bool _revalidateAgain = false;

  Future<void> initialize() => verifyAuthorization();

  Future<void> verifyAuthorization() {
    if (isClosed) return Future<void>.value();
    return _verification ??= _verify().whenComplete(() {
      _verification = null;
      if (_revalidateAgain && !isClosed) {
        _revalidateAgain = false;
        unawaited(verifyAuthorization());
      }
    });
  }

  Future<void> _verify() async {
    String? uid;
    try {
      uid = await _service.getOrCreateAnonymousUid();
      if (isClosed) return;

      final result = await _service.verifyAuthorization(uid);
      if (isClosed) return;

      if (result case AuthorizationApproved(:final employeeId)) {
        _watchApproval(uid, employeeId);
        if (state
            case AuthenticationAuthorizedState(
              uid: final currentUid,
              employeeId: final currentEmployee,
            )
            when currentUid == uid && currentEmployee == employeeId) {
          return;
        }
      } else {
        _stopApprovalMonitor();
        if (state.uid == uid &&
            ((result is AuthorizationDenied &&
                    state is AuthenticationDeniedState) ||
                (result is AuthorizationPending &&
                    state is AuthenticationPendingState))) {
          return;
        }
      }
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
      _stopApprovalMonitor();
      addError(error, stackTrace);
      emit(AuthenticationVerificationFailedState(uid: uid));
    }
  }

  void _watchApproval(String uid, String employeeId) {
    if (_monitoredApproval == (uid, employeeId)) return;
    _stopApprovalMonitor();
    _monitoredApproval = (uid, employeeId);
    _monitor = _service.watchRevalidation(uid, employeeId)?.listen((_) {
      if (_monitoredApproval == (uid, employeeId) && !isClosed) {
        if (_verification == null) {
          unawaited(verifyAuthorization());
        } else {
          _revalidateAgain = true;
        }
      }
    });
  }

  void _stopApprovalMonitor() {
    _monitoredApproval = null;
    _revalidateAgain = false;
    unawaited(_monitor?.cancel());
    _monitor = null;
  }

  @override
  Future<void> close() {
    _stopApprovalMonitor();
    return super.close();
  }
}
