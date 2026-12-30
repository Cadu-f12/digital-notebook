import 'dart:async';

import 'package:digital_notebook/main.dart';
import 'package:digital_notebook/models/authorization_record.dart';
import 'package:digital_notebook/repositories/auth_repository.dart';
import 'package:digital_notebook/repositories/authorization_repository.dart';
import 'package:digital_notebook/services/authentication_service.dart';
import 'package:digital_notebook/views/cubits/controllers/authentication_cubit.dart';
import 'package:digital_notebook/views/screens/authentication_screen.dart';
import 'package:digital_notebook/views/screens/records_placeholder_screen.dart';
import 'package:digital_notebook/views/widgets/authentication_gate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'The gate renders Cubit states and verifies authorization on tap',
    (tester) async {
      final repository = _TestAuthorizationRepository();
      await tester.pumpWidget(
        MyApp(
          home: BlocProvider(
            create: (_) => AuthenticationCubit(
              AuthenticationService(
                authRepository: _TestAuthRepository(),
                authorizationRepository: repository,
              ),
            )..initialize(),
            child: AuthenticationGate(
              authorizedBuilder: (_) => const RecordsPlaceholderScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bem-vindo!'), findsOneWidget);
      final uid = find.byType(SelectableText);
      expect(tester.widget<SelectableText>(uid).data, 'test-uid');
      expect(find.byType(RecordsPlaceholderScreen), findsNothing);
      expect(repository.checkedUids, ['test-uid']);

      final denial = Completer<AuthorizationRecord?>();
      repository.nextResult = denial.future;
      final verify = find.widgetWithText(FilledButton, 'Verificar autorização');
      await tester.ensureVisible(verify);
      await tester.tap(verify);
      await tester.pump();

      expect(tester.widget<FilledButton>(verify).onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(repository.checkedUids, ['test-uid', 'test-uid']);

      denial.complete(const AuthorizationRecord(enabled: false));
      await tester.pumpAndSettle();
      expect(find.text('Autorização negada'), findsOneWidget);
      expect(tester.widget<SelectableText>(uid).data, 'test-uid');
      expect(tester.widget<FilledButton>(verify).onPressed, isNotNull);

      repository.nextResult = Future.value(
        const AuthorizationRecord(enabled: true, employeeId: 'test-employee'),
      );
      await tester.ensureVisible(verify);
      await tester.tap(verify);
      await tester.pumpAndSettle();

      expect(find.byType(RecordsPlaceholderScreen), findsOneWidget);
      expect(find.text('Os registros de vendas aparecerão aqui.'), findsOneWidget);
      expect(find.byType(AuthenticationScreen), findsNothing);
      expect(repository.checkedUids, ['test-uid', 'test-uid', 'test-uid']);
    },
  );
}

class _TestAuthRepository implements AuthRepository {
  @override
  Future<String> getOrCreateAnonymousUid() async => 'test-uid';
}

class _TestAuthorizationRepository implements AuthorizationRepository {
  final checkedUids = <String>[];
  Future<AuthorizationRecord?> nextResult = Future.value();

  @override
  Future<AuthorizationRecord?> findByUid(String uid) {
    checkedUids.add(uid);
    return nextResult;
  }

  @override
  Future<bool> isEmployeeActive(String employeeId) async =>
      employeeId == 'test-employee';
}
