import 'package:digital_notebook/main.dart';
import 'package:digital_notebook/models/sale_record.dart';
import 'package:digital_notebook/views/cubits/controllers/sales_records_cubit.dart';
import 'package:digital_notebook/views/screens/sales_records_screen.dart';
import 'package:digital_notebook/views/widgets/sales_records_format.dart';
import 'package:digital_notebook/views/widgets/sales_records_grid.dart';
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
    final saleCell = find
        .ancestor(of: find.text(r'R$ 49,90'), matching: find.byType(Material))
        .first;
    expect(tester.widget<Material>(saleCell).color, Colors.white);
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

  testWidgets(
    'The empty grid fits two columns and aligns with the date button',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _pumpLedger(tester, sales: []);

      final dateButton = find
          .ancestor(
            of: find.text('Alterar data'),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Material && widget.shape is RoundedRectangleBorder,
            ),
          )
          .first;
      final frame = _gridFrame();
      final frameRect = tester.getRect(frame);
      final dateButtonRect = tester.getRect(dateButton);
      expect(frameRect.left, dateButtonRect.left);
      expect(frameRect.right, dateButtonRect.right);
      expect(frameRect.height, lessThan(200));
      expect(tester.widget<Material>(frame).clipBehavior, Clip.antiAlias);
      expect(find.text('Cartão').hitTestable(), findsOneWidget);
      expect(find.text('Dinheiro').hitTestable(), findsOneWidget);
      expect(find.text('Nova venda').hitTestable(), findsNWidgets(2));
      for (final shortcut in find.text('Nova venda').evaluate()) {
        final cell = shortcut.findAncestorWidgetOfExactType<Material>();
        expect(cell?.color, Colors.white);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'A longer grid scrolls within its frame and keeps the bottom bar fixed',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _pumpLedger(
        tester,
        sales: [
          for (var i = 1; i <= 10; i++)
            testSale(
              id: 'sale-$i',
              grossAmount: i * 100,
              soldAt: testInstant.add(Duration(minutes: i)),
            ),
        ],
      );

      final bottomBar = find.text('Registros');
      final originalBottomBarPosition = tester.getTopLeft(bottomBar);
      final originalFrame = tester.getRect(_gridFrame());
      final ledgerScroll = find.descendant(
        of: find.byKey(const PageStorageKey('sales-records-vertical')),
        matching: find.byType(Scrollable),
      );
      final lastSale = find.text(r'R$ 10,00');
      expect(lastSale.hitTestable(), findsNothing);

      await tester.scrollUntilVisible(lastSale, 150, scrollable: ledgerScroll);
      expect(lastSale.hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(bottomBar), originalBottomBarPosition);
      expect(tester.getRect(_gridFrame()), originalFrame);
      expect(tester.takeException(), isNull);
    },
  );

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

Finder _gridFrame() => find.descendant(
  of: find.byType(SalesRecordsGrid),
  matching: find.byWidgetPredicate(
    (widget) => widget is Material && widget.shape is RoundedRectangleBorder,
  ),
);

Future<void> _pumpLedger(
  WidgetTester tester, {
  TestColumnOrderPreferences? preferences,
  List<SaleRecord>? sales,
}) async {
  await tester.pumpWidget(
    MyApp(
      home: BlocProvider(
        create: (_) => SalesRecordsCubit(
          testService(
            sales:
                sales ??
                [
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
