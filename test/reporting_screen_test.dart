import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:digital_notebook/main.dart';
import 'package:digital_notebook/repositories/sales_records_repository.dart';
import 'package:digital_notebook/services/reporting_service.dart';
import 'package:digital_notebook/services/sale_mutation_service.dart';
import 'package:digital_notebook/services/sales_records_service.dart';
import 'package:digital_notebook/services/store_calendar.dart';
import 'package:digital_notebook/views/cubits/controllers/reporting_cubit.dart';
import 'package:digital_notebook/views/cubits/controllers/sale_actions_cubit.dart';
import 'package:digital_notebook/views/cubits/controllers/sales_records_cubit.dart';
import 'package:digital_notebook/views/screens/commission_screen.dart';
import 'package:digital_notebook/views/screens/reports_screen.dart';
import 'package:digital_notebook/views/screens/sales_records_screen.dart';
import 'package:digital_notebook/views/widgets/reporting_widgets.dart';
import 'package:digital_notebook/views/widgets/sales_month_grid.dart';
import 'package:digital_notebook/views/widgets/sales_records_format.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/sales_records_fixtures.dart';

void main() {
  testWidgets(
    'Reports use neutral detail colors and preserve blue accents and filters',
    (tester) async {
      final firestore = await _pumpApp(tester);
      await tester.tap(find.byIcon(Icons.bar_chart));
      await tester.pumpAndSettle();

      final date = find.widgetWithText(TextButton, '30/12/2026');
      expect(
        DefaultTextStyle.of(tester.element(find.text('30/12/2026')))
            .style
            .color,
        recordsInk,
      );
      for (final arrow in [
        find.descendant(
          of: date,
          matching: find.byIcon(Icons.keyboard_arrow_down),
        ),
        find.descendant(
          of: find.byTooltip('Dia anterior'),
          matching: find.byIcon(Icons.chevron_left),
        ),
        find.descendant(
          of: find.byTooltip('Próximo dia'),
          matching: find.byIcon(Icons.chevron_right),
        ),
      ]) {
        expect(IconTheme.of(tester.element(arrow)).color, recordsSecondaryInk);
      }
      final selectedPeriod = find.widgetWithText(ChoiceChip, 'Dia');
      expect(
        tester.widget<ChoiceChip>(selectedPeriod).checkmarkColor,
        recordsBlue,
      );

      final totalCard = _reportCard('Total vendido (bruto)');
      expect(tester.widget<ReportCard>(totalCard).surface, recordsBlueSurface);
      expect(tester.widget<ReportCard>(totalCard).outlined, isTrue);
      expect(
        tester.widget<Text>(find.text(r'R$ 30,00')).style?.color,
        recordsBlue,
      );
      for (final method in ['Cartão', 'Dinheiro']) {
        expect(
          tester.widget<ReportCard>(_reportCard(method)).surface,
          recordsNeutralSurface,
        );
      }
      final cardGross = find.descendant(
        of: _reportCard('Cartão'),
        matching: find.text(r'R$ 10,00'),
      );
      expect(tester.widget<Text>(cardGross).style?.color, recordsInk);
      expect(find.text('Taxa (4%)'), findsOneWidget);
      expect(find.text(r'− R$ 0,40'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text(r'R$ 9,60')).style?.color,
        recordsInk,
      );
      expect(find.text('Valor líquido'), findsOneWidget);
      expect(find.text('Ana Lima'), findsOneWidget);
      final employeeCard = find.descendant(
        of: find.byType(ReportEmployeeSelector),
        matching: find.byType(ReportCard),
      );
      expect(
        tester.widget<ReportCard>(employeeCard).surface,
        recordsNeutralSurface,
      );
      final bars = find.byType(LinearProgressIndicator);
      expect(
        tester
            .widgetList<LinearProgressIndicator>(bars)
            .map((bar) => bar.backgroundColor),
        everyElement(recordsNeutralSurface),
      );
      expect(
        tester
            .widgetList<LinearProgressIndicator>(bars)
            .map((bar) => bar.color),
        containsAll([
          employeeAccent('#006600', surface: recordsNeutralSurface),
          employeeAccent('#DC2626', surface: recordsNeutralSurface),
        ]),
      );

      await _chooseEmployee(tester, 'Bia Costa');
      expect(find.text('Ana Lima'), findsNothing);
      expect(find.text('Bia Costa'), findsWidgets);
      final title = find.descendant(
        of: find.byType(ReportsScreen),
        matching: find.text('Relatórios'),
      );
      expect(tester.widget<Text>(title).style?.color, recordsBlue);
      final employee = find.descendant(
        of: find.byType(ReportEmployeeSelector),
        matching: find.text('Bia Costa'),
      );
      expect(
        tester.widget<Text>(employee).style?.color,
        employeeAccent('#DC2626', surface: recordsNeutralSurface),
      );
      await tester.tap(find.text('Mês'));
      await tester.pumpAndSettle();
      expect(find.text(r'R$ 25,00'), findsWidgets);

      await firestore.doc('payment_methods/card').update({
        'operationFeeRate': 425,
      });
      await tester.pumpAndSettle();
      expect(find.text('Taxa (4,25%)'), findsOneWidget);
      await tester.tap(find.text('Adicionar'));
      await tester.pumpAndSettle();
      expect(find.text('Nova venda'), findsOneWidget);
      await tester.tap(find.byTooltip('Fechar formulário'));
      await tester.pumpAndSettle();
      expect(find.byType(ReportsScreen), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Mês'))
            .selected,
        isTrue,
      );
      expect(find.text('Bia Costa'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('A report moves a corrected sale to its new store date', (
    tester,
  ) async {
    final firestore = await _pumpApp(tester);
    await tester.tap(find.byIcon(Icons.bar_chart));
    await tester.pumpAndSettle();
    await firestore.doc('sales/card_today').update({
      'soldAt': Timestamp.fromDate(DateTime.utc(2026, 12, 31, 3)),
    });
    await tester.pumpAndSettle();
    expect(find.text(r'R$ 30,00'), findsNothing);
    expect(find.text(r'R$ 20,00'), findsWidgets);
    await tester.tap(find.byTooltip('Próximo dia'));
    await tester.pumpAndSettle();
    expect(find.text('31/12/2026'), findsOneWidget);
    expect(find.text(r'R$ 20,00'), findsNothing);
    expect(find.text(r'R$ 10,00'), findsWidgets);
  });

  testWidgets('Period pickers fit a narrow screen with enlarged text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpApp(tester, size: const Size(320, 720));
    await tester.tap(find.byIcon(Icons.bar_chart));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mês'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('dezembro de 2026'));
    await tester.pumpAndSettle();
    final month = find.text('nov.');
    await tester.ensureVisible(month);
    await tester.tap(month);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('novembro de 2026'), findsOneWidget);

    await tester.tap(find.text('Ano'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    expect(find.text('Selecionar ano'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);

    tester
        .element(find.byType(ReportsScreen))
        .read<ReportingCubit>()
        .selectDate(DateTime.utc(1));
    await tester.pumpAndSettle();
    final previous = find.widgetWithIcon(IconButton, Icons.chevron_left);
    expect(tester.widget<IconButton>(previous).onPressed, isNull);
    final previousArrow = find.descendant(
      of: previous,
      matching: find.byIcon(Icons.chevron_left),
    );
    expect(
      IconTheme.of(tester.element(previousArrow)).color,
      isNot(recordsSecondaryInk),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Calculates individually entered days across months in a dedicated view',
    (tester) async {
      await _pumpApp(tester, size: const Size(390, 900));
      await tester.tap(find.byIcon(Icons.bar_chart));
      await tester.pumpAndSettle();
      await _chooseEmployee(tester, 'Ana Lima');
      final button = find.text('Calcular comissão e diárias');
      await _reveal(tester, button, ReportsScreen);
      final action = find.ancestor(
        of: button,
        matching: find.byType(FilledButton),
      );
      final buttonMaterial = find.descendant(
        of: action,
        matching: find.byType(Material),
      );
      expect(tester.widget<Material>(buttonMaterial.first).color, recordsBlue);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.byType(CommissionScreen), findsOneWidget);
      expect(find.byIcon(Icons.bar_chart), findsNothing);
      expect(find.text('Ana Lima'), findsWidgets);
      final employeeCard = find.descendant(
        of: find.byType(ReportEmployeeSelector),
        matching: find.byType(ReportCard),
      );
      expect(
        tester.widget<ReportCard>(employeeCard).surface,
        recordsBlueSurface,
      );
      await tester.tap(find.text('30'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Próximo mês'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SalesMonthGrid),
          matching: find.text('1'),
        ),
      );
      await tester.pumpAndSettle();

      final december = _dailyField('30/12/2026');
      final january = _dailyField('01/01/2027');
      await _reveal(tester, december, CommissionScreen);
      expect(tester.widget<TextField>(december).controller?.text, '');
      await tester.enterText(december, '50,00');
      await tester.pumpAndSettle();
      await _reveal(tester, find.text('Total parcial'), CommissionScreen);
      expect(find.text('Total parcial'), findsOneWidget);

      await tester.drag(find.byType(Scrollable).first, const Offset(0, 480));
      await tester.pumpAndSettle();
      await _reveal(tester, january, CommissionScreen);
      await tester.enterText(january, '0');
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await _reveal(tester, find.text(r'R$ 50,20'), CommissionScreen);
      expect(find.text('Total parcial'), findsNothing);
      expect(
        tester.widget<Text>(find.text(r'R$ 50,20')).style?.color,
        recordsBlue,
      );
      expect(find.text('Diária padrão'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(ReportsScreen), findsOneWidget);
      expect(find.text('Ana Lima'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}

Finder _reportCard(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(ReportCard));

Finder _dailyField(String date) => find.byWidgetPredicate(
  (widget) =>
      widget is TextField && widget.decoration?.labelText == 'Diária de $date',
);

Future<void> _reveal(WidgetTester tester, Finder item, Type scope) async {
  final scrollable = find
      .descendant(of: find.byType(scope), matching: find.byType(Scrollable))
      .first;
  if (!tester.any(item)) {
    await tester.scrollUntilVisible(item, 180, scrollable: scrollable);
  }
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
}

Future<void> _chooseEmployee(WidgetTester tester, String name) async {
  final selector = find.descendant(
    of: find.byType(ReportEmployeeSelector),
    matching: find.byType(DropdownButton<String>),
  );
  await tester.tap(selector);
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

Future<FakeFirebaseFirestore> _pumpApp(
  WidgetTester tester, {
  Size size = const Size(412, 1000),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final firestore = FakeFirebaseFirestore();
  await firestore.doc('employees/one').set({
    'name': 'Ana Lima',
    'shortName': 'Ana',
    'color': '#006600',
    'active': true,
  });
  await firestore.doc('employees/two').set({
    'name': 'Bia Costa',
    'shortName': 'Bia',
    'color': '#DC2626',
    'active': false,
  });
  await firestore.doc('payment_methods/card').set({
    'name': 'Cartão',
    'active': true,
    'commissionRate': 200,
    'operationFeeRate': 400,
  });
  await firestore.doc('payment_methods/cash').set({
    'name': 'Dinheiro',
    'active': true,
    'commissionRate': 100,
  });
  for (final (id, employee, method, amount, instant) in [
    ('card_today', 'one', 'card', 1000, testInstant),
    ('cash_today', 'two', 'cash', 2000, testInstant),
    ('cash_earlier', 'two', 'cash', 500, DateTime.utc(2026, 12, 27, 12)),
  ]) {
    await firestore.doc('sales/$id').set({
      'employeeRef': firestore.doc('employees/$employee'),
      'paymentMethodRef': firestore.doc('payment_methods/$method'),
      'productName': 'Bolsa',
      'quantity': 1,
      'grossAmount': amount,
      'soldAt': Timestamp.fromDate(instant),
    });
  }
  final calendar = StoreCalendar(now: () => testInstant);
  final sales = SaleRepository(firestore);
  final employees = EmployeeRepository(firestore);
  final methods = PaymentMethodRepository(firestore);
  final records = SalesRecordsService(
    calendar: calendar,
    watchSales: sales.watchSoldBetween,
    watchEmployees: employees.watchAll,
    watchPaymentMethods: methods.watchAll,
  );
  final reporting = ReportingService(
    calendar: calendar,
    watchSoldBetween: sales.watchSoldBetween,
    watchEmployees: employees.watchAll,
    watchPaymentMethods: methods.watchAll,
    watchEmployeeHistory: sales.watchEmployeeHistory,
  );
  await tester.pumpWidget(
    MyApp(
      home: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) =>
                SalesRecordsCubit(records, TestColumnOrderPreferences())
                  ..initialize(),
          ),
          BlocProvider(
            create: (_) =>
                SaleActionsCubit(SaleMutationService(sales, calendar)),
          ),
        ],
        child: SalesRecordsScreen(
          verifiedEmployeeId: 'one',
          reporting: reporting,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return firestore;
}
