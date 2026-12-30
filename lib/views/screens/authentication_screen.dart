import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/states/authentication_states.dart';

class AuthenticationScreen extends StatefulWidget {
  const AuthenticationScreen({
    super.key,
    required this.authenticationState,
    required this.onVerify,
    this.isVerifying = false,
  });

  final AuthenticationState authenticationState;
  final bool isVerifying;
  final VoidCallback onVerify;

  @override
  State<AuthenticationScreen> createState() => _AuthenticationScreenState();
}

class _AuthenticationScreenState extends State<AuthenticationScreen> {
  static const _blue = Color(0xFF3158BE);
  static const _ink = Color(0xFF172337);
  static const _muted = Color(0xFF516077);
  static const _border = Color(0xFFDCE2EC);

  Future<void> _copyUid(String uid) async {
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: uid));
      message = 'UID copiado!';
    } on PlatformException {
      message = 'Não foi possível copiar o UID.';
    }
    if (!mounted || widget.authenticationState.uid != uid) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.authenticationState;
    final denied = state is AuthenticationDeniedState;
    final offline = state is AuthenticationFirstAccessOfflineState;
    final failed = state is AuthenticationVerificationFailedState;
    final uid = state.uid;
    final presentation = switch (state) {
      AuthenticationPendingState() => (
        'Bem-vindo!',
        'Envie o código abaixo ao administrador para liberar seu acesso. '
            'Depois, toque em Verificar autorização.',
      ),
      AuthenticationDeniedState() => (
        'Autorização negada',
        'Seu acesso ao Caderno Digital não está autorizado. '
            'Entre em contato com o administrador para liberar seu acesso. '
            'Depois, toque em Verificar autorização.',
      ),
      AuthenticationFirstAccessOfflineState() => (
        'Conecte-se à internet para o primeiro acesso',
        null,
      ),
      AuthenticationVerificationFailedState() => (
        'Não foi possível verificar o acesso',
        'Toque em Tentar novamente para verificar sua autorização.',
      ),
      AuthenticationInitialState() || AuthenticationAuthorizedState() => null,
    };
    if (presentation == null) {
      return state is AuthenticationInitialState
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : const SizedBox.shrink();
    }
    final (title, description) = presentation;

    return Scaffold(
      backgroundColor: const Color(0xFFECF0F5),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                margin: EdgeInsets.zero,
                color: Colors.white,
                elevation: 1,
                shadowColor: const Color(0x22354B74),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: const BorderSide(color: _border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(denied: denied),
                    const Divider(height: 1, color: _border),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 26),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: _buildStatusIcon(
                              denied: denied,
                              offline: offline,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: const TextStyle(
                                color: _ink,
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                          ),
                          if (description != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              description,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 16,
                                height: 1.5,
                              ),
                            ),
                          ],
                          if (uid != null) ...[
                            const SizedBox(height: 26),
                            _buildUidField(uid),
                          ],
                          const SizedBox(height: 24),
                          FilledButton.icon(
                            onPressed: widget.isVerifying
                                ? null
                                : widget.onVerify,
                            style: FilledButton.styleFrom(
                              backgroundColor: _blue,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 49),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            icon: widget.isVerifying
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: _blue,
                                      semanticsLabel:
                                          'Verificação em andamento',
                                    ),
                                  )
                                : const Icon(Icons.sync_rounded, size: 20),
                            label: Text(
                              offline || failed
                                  ? 'Tentar novamente'
                                  : 'Verificar autorização',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader({required bool denied}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _blue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.menu_book_outlined, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Caderno Digital',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  denied ? 'Acesso bloqueado' : 'Primeiro acesso',
                  style: const TextStyle(color: _muted, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusIcon({required bool denied, required bool offline}) {
    final color = denied ? const Color(0xFFB3261E) : _blue;
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: denied ? const Color(0xFFFBE9E9) : const Color(0xFFE9EEFC),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(
        child: offline
            ? Icon(Icons.wifi_off_rounded, size: 30, color: color)
            : Stack(
                alignment: Alignment.center,
                children: [
                  Icon(Icons.shield_outlined, size: 34, color: color),
                  Icon(
                    denied ? Icons.close_rounded : Icons.lock_outline_rounded,
                    size: 14,
                    color: color,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildUidField(String uid) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Seu código de acesso (UID)',
          style: TextStyle(
            color: _ink,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFF2F5FB),
            border: Border.all(color: _border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 5, 5, 5),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    uid,
                    style: const TextStyle(
                      color: Color(0xFF24416D),
                      fontFamily: 'monospace',
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Copiar UID',
                  onPressed: () => _copyUid(uid),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  style: IconButton.styleFrom(
                    foregroundColor: _blue,
                    backgroundColor: Colors.white,
                    minimumSize: const Size.square(48),
                    shape: RoundedRectangleBorder(
                      side: const BorderSide(color: _border),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
