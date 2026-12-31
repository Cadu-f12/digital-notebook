import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/controllers/authentication_cubit.dart';
import '../cubits/states/authentication_states.dart';
import '../screens/authentication_screen.dart';

class AuthenticationGate extends StatefulWidget {
  const AuthenticationGate({super.key, required this.authorizedBuilder});

  final WidgetBuilder authorizedBuilder;

  @override
  State<AuthenticationGate> createState() => _AuthenticationGateState();
}

class _AuthenticationGateState extends State<AuthenticationGate> {
  bool _isVerifying = false;

  Future<void> _verifyAuthorization() async {
    if (_isVerifying) return;
    final cubit = context.read<AuthenticationCubit>();
    setState(() => _isVerifying = true);
    try {
      await cubit.verifyAuthorization();
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthenticationCubit, AuthenticationState>(
      listenWhen: (previous, current) =>
          previous is AuthenticationAuthorizedState &&
          (current is! AuthenticationAuthorizedState ||
              current.uid != previous.uid ||
              current.employeeId != previous.employeeId),
      listener: (context, _) {
        ScaffoldMessenger.of(context).clearSnackBars();
        Navigator.of(context).popUntil((route) => route.isFirst);
      },
      builder: (context, state) {
        if (state is AuthenticationAuthorizedState) {
          return widget.authorizedBuilder(context);
        }
        return AuthenticationScreen(
          authenticationState: state,
          isVerifying: _isVerifying,
          onVerify: _verifyAuthorization,
        );
      },
    );
  }
}
