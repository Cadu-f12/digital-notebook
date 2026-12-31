import 'package:digital_notebook/main.dart';
import 'package:digital_notebook/views/cubits/controllers/sales_records_cubit.dart';
import 'package:digital_notebook/views/screens/sales_records_screen.dart';
import 'package:digital_notebook/views/widgets/sales_records_format.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/sales_records_fixtures.dart';

void main() {
  testWidgets('The date changes only after confirmation', (tester) async {
    await _pumpLedger(tester);
    const today = 'Quarta-feira, 30/12/2026';
    const yesterday = 'Terça-feira, 29/12/2026';
    expect(find.text(today), findsOneWidget);

    await tester.tap(find.text('Alterar data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('29'));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text(today), findsOneWidget);

    await tester.tap(find.text('Alterar data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('29'));
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text(yesterday), findsOneWidget);
    expect(find.text('Nenhuma venda registrada nesta data.'), findsOneWidget);
  });

  testWidgets('A narrow ledger scrolls to additional methods and shows notes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(340, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpLedger(tester);

    expect(find.text('Aguardando sincronização'), findsOneWidget);
    await tester.tap(find.text('R\$ 49,90'));
    await tester.pumpAndSettle();
    expect(find.text('Detalhes da venda'), findsOneWidget);
    expect(find.text('Ana Lima'), findsOneWidget);
    expect(find.text('Observação'), findsNothing);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    final scroll = find.byWidgetPredicate(
      (widget) =>
          widget is SingleChildScrollView &&
          widget.scrollDirection == Axis.horizontal,
    );
    await tester.drag(scroll, const Offset(-230, 0));
    await tester.pumpAndSettle();
    expect(find.text('Vale antigo').hitTestable(), findsOneWidget);
    await tester.tap(find.text('R\$ 21,00'));
    await tester.pumpAndSettle();
    expect(find.text('Bia Costa'), findsOneWidget);
    expect(find.text('Observação'), findsOneWidget);
    expect(
      find.text('Separar a peça.\nA cliente volta amanhã.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Long pressing a header saves the new column order', (
    tester,
  ) async {
    final preferences = TestColumnOrderPreferences();
    await _pumpLedger(tester, preferences: preferences);

    final card = find.text('Cartão');
    final cash = find.text('Dinheiro');
    final drag = await tester.startGesture(tester.getCenter(card));
    await tester.pump(const Duration(milliseconds: 600));
    await drag.moveTo(tester.getCenter(cash));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();

    expect(tester.getCenter(cash).dx, lessThan(tester.getCenter(card).dx));
    expect(preferences.saved, ['cash', 'card', 'legacy']);
  });

  test('A white employee color is darkened to readable contrast', () {
    final luminance = employeeAccent('#FFFFFF').computeLuminance();
    expect(1.05 / (luminance + 0.05), greaterThanOrEqualTo(4.5));
  });
}

Future<void> _pumpLedger(
  WidgetTester tester, {
  TestColumnOrderPreferences? preferences,
}) async {
  await tester.pumpWidget(
    MyApp(
      home: BlocProvider(
        create: (_) => SalesRecordsCubit(
          testService(
            sales: [
              testSale(pending: true, notes: '  '),
              testSale(
                id: 'history',
                employee: 'two',
                method: 'legacy',
                grossAmount: 2100,
                notes: 'Separar a peça.\nA cliente volta amanhã.',
              ),
            ],
          ),
          preferences ?? TestColumnOrderPreferences(),
        )..initialize(),
        child: const SalesRecordsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
