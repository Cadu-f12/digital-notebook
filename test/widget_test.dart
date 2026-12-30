import 'package:digital_notebook/authentication_preview.dart';
import 'package:digital_notebook/views/cubits/states/authentication_states.dart';
import 'package:digital_notebook/views/screens/authentication_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Preview switches between pending and denied with the same UID', (
    tester,
  ) async {
    await tester.pumpWidget(const AuthenticationPreviewApp());

    expect(find.byType(AuthenticationScreen), findsOneWidget);
    expect(find.text('Primeiro acesso'), findsOneWidget);
    expect(find.text('Bem-vindo!'), findsOneWidget);
    final uid = tester.widget<SelectableText>(find.byType(SelectableText)).data;
    expect(uid, isNotEmpty);

    await tester.tap(find.text('Acesso negado'));
    await tester.pumpAndSettle();

    expect(find.text('Acesso bloqueado'), findsOneWidget);
    expect(find.text('Autorização negada'), findsOneWidget);
    expect(find.text('Verificar autorização'), findsOneWidget);
    expect(find.byTooltip('Copiar UID'), findsOneWidget);
    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      uid,
    );

    await tester.tap(find.text('Pendente'));
    await tester.pumpAndSettle();

    expect(find.text('Bem-vindo!'), findsOneWidget);
  });

  testWidgets(
    'Verification disables its action and preserves the denied state',
    (tester) async {
      await tester.pumpWidget(const AuthenticationPreviewApp());
      await tester.tap(find.text('Acesso negado'));
      await tester.pumpAndSettle();

      final verifyButton = find.widgetWithText(
        FilledButton,
        'Verificar autorização',
      );
      await tester.ensureVisible(verifyButton);
      await tester.tap(verifyButton);
      await tester.pump();

      expect(tester.widget<FilledButton>(verifyButton).onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(tester.widget<FilledButton>(verifyButton).onPressed, isNotNull);
      expect(find.text('Autorização negada'), findsOneWidget);
    },
  );

  testWidgets('Offline first access hides the UID until the simulated retry', (
    tester,
  ) async {
    await tester.pumpWidget(const AuthenticationPreviewApp());
    await tester.tap(find.text('Sem conexão'));
    await tester.pumpAndSettle();

    expect(
      find.text('Conecte-se à internet para o primeiro acesso'),
      findsOneWidget,
    );
    expect(find.byType(SelectableText), findsNothing);
    expect(find.byTooltip('Copiar UID'), findsNothing);

    await tester.tap(find.text('Tentar novamente'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.text('Bem-vindo!'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
  });

  testWidgets('Long UID wraps and the copy action writes the complete value', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    String? clipboardText;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    const uid = 'longExampleUidForWrapping9876543210longExampleUid1234567890';
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.6)),
          child: child!,
        ),
        home: AuthenticationScreen(
          authenticationState: const AuthenticationPendingState(uid: uid),
          onVerify: () {},
        ),
      ),
    );

    final code = find.byType(SelectableText);
    final copy = find.byTooltip('Copiar UID');
    await tester.ensureVisible(copy);
    await tester.pumpAndSettle();

    expect(tester.widget<SelectableText>(code).data, uid);
    expect(tester.getSize(code).height, greaterThan(45));

    await tester.tap(copy);
    await tester.pumpAndSettle();

    expect(clipboardText, uid);
    expect(find.text('UID copiado!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
