import 'package:material_ui/material_ui.dart';

import 'main.dart' show MyApp;
import 'views/cubits/states/authentication_states.dart';
import 'views/screens/authentication_screen.dart';

void main() => runApp(const AuthenticationPreviewApp());

class AuthenticationPreviewApp extends StatelessWidget {
  const AuthenticationPreviewApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const MyApp(home: _AuthenticationPreview());
}

class _AuthenticationPreview extends StatefulWidget {
  const _AuthenticationPreview();

  @override
  State<_AuthenticationPreview> createState() => _AuthenticationPreviewState();
}

class _AuthenticationPreviewState extends State<_AuthenticationPreview> {
  static const _previewUid = 'UIDdeExemplo7nB3mQ9wX2rK5pV8';
  static const _pending = AuthenticationPendingState(uid: _previewUid);

  AuthenticationState _authenticationState = _pending;
  bool _isVerifying = false;

  Future<void> _simulateVerification() async {
    if (_isVerifying) return;
    setState(() => _isVerifying = true);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    setState(() {
      if (_authenticationState is AuthenticationFirstAccessOfflineState) {
        _authenticationState = _pending;
      }
      _isVerifying = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      child: Column(
        children: [
          Expanded(
            child: AuthenticationScreen(
              authenticationState: _authenticationState,
              isVerifying: _isVerifying,
              onVerify: _simulateVerification,
            ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              children: [
                Text(
                  'Prévia da autenticação',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    for (final (state, label) in const [
                      (_pending, 'Pendente'),
                      (
                        AuthenticationDeniedState(uid: _previewUid),
                        'Acesso negado',
                      ),
                      (AuthenticationFirstAccessOfflineState(), 'Sem conexão'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: state == _authenticationState,
                        onSelected: _isVerifying
                            ? null
                            : (_) =>
                                  setState(() => _authenticationState = state),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
