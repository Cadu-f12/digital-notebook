import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digital_notebook/main.dart';
import 'package:digital_notebook/models/employee_record.dart';
import 'package:digital_notebook/models/records_snapshot.dart';
import 'package:digital_notebook/models/sale_draft.dart';
import 'package:digital_notebook/models/sale_record.dart';
import 'package:digital_notebook/models/sale_write_stage.dart';
import 'package:digital_notebook/repositories/sales_records_repository.dart';
import 'package:digital_notebook/services/sale_mutation_service.dart';
import 'package:digital_notebook/services/sales_records_service.dart';
import 'package:digital_notebook/services/store_calendar.dart';
import 'package:digital_notebook/views/cubits/controllers/sale_actions_cubit.dart';
import 'package:digital_notebook/views/cubits/controllers/sales_records_cubit.dart';
import 'package:digital_notebook/views/screens/sale_form_screen.dart';
import 'package:digital_notebook/views/screens/sales_records_screen.dart';
import 'package:digital_notebook/views/widgets/sales_records_format.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/sales_records_fixtures.dart';

void main() {
  testWidgets('The greeting stays while the selected day loads', (
    tester,
  ) async {
    final releaseDay = Completer<void>();
    await _pumpApp(
      tester,
      FakeFirebaseFirestore(),
      waitForEarlierDay: releaseDay.future,
    );

    final greeting = _greeting('Ana Lima');
    expect(greeting, findsOneWidget);
    final changeDate = find.text('Alterar data');
    expect(
      tester.getTopLeft(greeting).dy,
      greaterThan(tester.getBottomLeft(changeDate).dy),
    );
    expect(tester.getTopLeft(greeting).dx, tester.getTopLeft(changeDate).dx);
    final personIcon = find.byIcon(Icons.person_outline);
    final calendarIcon = find.byIcon(Icons.calendar_month_outlined);
    expect(tester.getCenter(personIcon).dx, tester.getCenter(calendarIcon).dx);
    expect(tester.widget<Icon>(personIcon).color, recordsBlue);
    expect(
      tester.widget<Text>(greeting).style?.color,
      tester.widget<Text>(changeDate).style?.color,
    );
    _expectBlueDateButton(tester);

    await tester.tap(find.text('Alterar data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('29'));
    await tester.tap(find.text('Confirmar'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(greeting, findsOneWidget);

    releaseDay.complete();
    await tester.pumpAndSettle();
    expect(find.text('Terça-feira, 29/12/2026'), findsOneWidget);
    expect(greeting, findsOneWidget);
  });

  testWidgets('A long name wraps with accessible color and larger text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const name = 'Beatriz Costa de Almeida dos Santos';
    const color = '#FFFFFF';
    await _pumpApp(
      tester,
      FakeFirebaseFirestore(),
      employeeId: 'two',
      secondName: name,
      secondColor: color,
    );

    final greeting = _greeting(name);
    expect(greeting, findsOneWidget);
    expect(_greeting('Ana Lima'), findsNothing);
    final span = tester.widget<Text>(greeting).textSpan! as TextSpan;
    final nameSpan = span.children!.single as TextSpan;
    expect(span.text, 'Olá, ');
    expect(nameSpan.text, name);
    expect(nameSpan.style?.color, employeeAccent(color));
    expect(nameSpan.style?.fontWeight, FontWeight.w700);
    expect(tester.getSize(greeting).height, greaterThan(14 * 1.8 * 1.4));
    expect(
      tester.getTopLeft(greeting).dx,
      tester.getTopLeft(find.text('Alterar data')).dx,
    );
    await tester.ensureVisible(greeting);
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(greeting).dy,
      lessThanOrEqualTo(
        tester
            .getBottomLeft(find.byKey(const ValueKey('sales-records-header')))
            .dy,
      ),
    );
    _expectBlueDateButton(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A missing employee name leaves a generic greeting', (
    tester,
  ) async {
    await _pumpApp(tester, FakeFirebaseFirestore(), employeeId: 'missing');
    expect(find.text('Olá!'), findsOneWidget);
    expect(find.textContaining('missing'), findsNothing);
  });

  testWidgets('Server acknowledgement clears only the matching sale badge', (
    tester,
  ) async {
    final firestore = FakeFirebaseFirestore();
    final create = StreamController<SaleWriteStage>();
    final update = StreamController<SaleWriteStage>();
    addTearDown(() {
      if (!create.isClosed) unawaited(create.close());
      if (!update.isClosed) unawaited(update.close());
    });
    final first = testSale(id: 'confirmed-sale', pending: true);
    final second = testSale(
      id: 'unconfirmed-sale',
      method: 'cash',
      grossAmount: 7000,
      pending: true,
    );
    await _pumpApp(
      tester,
      firestore,
      repository: _StagedSaleRepository(
        firestore,
        create.stream,
        update.stream,
      ),
      salesOverride: [first, second],
    );
    final badge = find.text('Aguardando sincronização');
    final firstCell = find
        .ancestor(of: find.text(r'R$ 49,90'), matching: find.byType(Material))
        .first;
    final firstBadge = find.descendant(of: firstCell, matching: badge);
    expect(firstBadge, findsOneWidget);
    expect(badge, findsNWidgets(2));

    final screen = tester.element(find.byType(SalesRecordsScreen));
    final actions = screen.read<SaleActionsCubit>();
    const draft = SaleDraft(
      productName: 'Bolsa',
      quantity: 2,
      grossAmount: 4990,
      paymentMethodId: 'card',
    );
    final createResponse = actions.submit(
      CreateSale(NewSaleIdentity(first.id, first.soldAt), 'one', draft),
      employee: const EmployeeRecord(
        id: 'one',
        name: 'Ana Lima',
        shortName: 'Ana',
        color: '#006600',
        active: true,
      ),
      methods: testMethods,
    );
    create.add(SaleWriteStage.local);
    await tester.pump();
    expect(await createResponse, isNull);
    expect(badge, findsNWidgets(2));

    create.add(SaleWriteStage.confirmed);
    unawaited(create.close());
    await tester.pumpAndSettle();
    expect(find.text('Venda sincronizada.'), findsOneWidget);
    expect(firstBadge, findsNothing);
    expect(badge, findsOneWidget);
    expect(find.text(r'R$ 49,90'), findsOneWidget);

    await screen.read<SalesRecordsCubit>().retry();
    await tester.pumpAndSettle();
    expect(firstBadge, findsNothing);
    expect(badge, findsOneWidget);

    final updateResponse = actions.submit(EditSale(first, draft));
    update.add(SaleWriteStage.local);
    await tester.pumpAndSettle();
    expect(await updateResponse, isNull);
    expect(firstBadge, findsOneWidget);
    expect(badge, findsNWidgets(2));
  });

  testWidgets(
    'The center button starts without payment and saves an integer amount',
    (tester) async {
      final firestore = FakeFirebaseFirestore();
      await _pumpApp(tester, firestore);

      await tester.tap(find.text('Adicionar'));
      await tester.pumpAndSettle();
      expect(find.text('Nova venda'), findsOneWidget);
      expect(find.text('Ana Lima'), findsOneWidget);
      final method = find.widgetWithText(ChoiceChip, 'Cartão');
      expect(tester.widget<ChoiceChip>(method).selected, isFalse);
      expect(find.text('Data da venda'), findsNothing);
      final save = find.widgetWithText(FilledButton, 'Registrar venda');
      final disabledSave = tester.widget<FilledButton>(save);
      expect(disabledSave.onPressed, isNull);
      expect(
        _buttonBackground(tester, save),
        disabledSave
            .defaultStyleOf(tester.element(save))
            .backgroundColor!
            .resolve({WidgetState.disabled}),
      );

      await tester.enterText(find.byType(TextField).at(0), 'Bermuda');
      await tester.enterText(find.byType(TextField).at(1), '50,00');
      await tester.ensureVisible(method);
      await tester.tap(method);
      await tester.pumpAndSettle();
      _expectSaleFormColors(
        tester,
        title: 'Nova venda',
        employee: 'Ana Lima',
        employeeColor: '#006600',
        method: 'Cartão',
      );
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(_buttonBackground(tester, save), recordsBlue);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(find.byType(SaleFormScreen), findsNothing);
      final saved = (await firestore.collection('sales').get()).docs.single
          .data();
      expect(saved['grossAmount'], 5000);
      expect(saved['employeeRef'], firestore.doc('employees/one'));
      expect(saved['paymentMethodRef'], firestore.doc('payment_methods/card'));
      expect(find.text(r'R$ 50,00'), findsOneWidget);
    },
  );

  testWidgets(
    'An empty cell preselects its method and deletion needs confirmation',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const sellerColor = '#FFFFFF';
      final firestore = FakeFirebaseFirestore();
      await firestore.doc('sales/sale').set({
        'employeeRef': firestore.doc('employees/two'),
        'paymentMethodRef': firestore.doc('payment_methods/card'),
        'productName': 'Bermuda',
        'quantity': 1,
        'grossAmount': 5000,
        'soldAt': Timestamp.fromDate(testInstant),
      });
      await _pumpApp(tester, firestore, secondColor: sellerColor);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('cash')),
          matching: find.text('Nova venda'),
        ),
      );
      await tester.pumpAndSettle();
      _expectSaleFormColors(
        tester,
        title: 'Nova venda',
        employee: 'Ana Lima',
        employeeColor: '#006600',
        method: 'Dinheiro',
      );
      await tester.tap(find.byTooltip('Fechar formulário'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      _expectSaleFormColors(
        tester,
        title: 'Editar venda',
        employee: 'Bia Costa',
        employeeColor: sellerColor,
        method: 'Cartão',
      );
      final nameColor = tester
          .widget<Text>(find.text('Bia Costa'))
          .style!
          .color!;
      expect(
        (recordsBlueSurface.computeLuminance() + 0.05) /
            (nameColor.computeLuminance() + 0.05),
        greaterThanOrEqualTo(4.5),
      );
      final save = find.widgetWithText(FilledButton, 'Atualizar venda');
      expect(_buttonBackground(tester, save), recordsBlue);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
        'Bermuda',
      );
      final calendarIcon = find.byIcon(Icons.calendar_month_outlined);
      final date = find.ancestor(
        of: calendarIcon,
        matching: find.byType(FilledButton),
      );
      expect(_buttonBackground(tester, date), recordsBlueSurface);
      expect(
        tester.widget<FilledButton>(date).style!.foregroundColor!.resolve({}),
        recordsInk,
      );
      expect(IconTheme.of(tester.element(calendarIcon)).color, recordsBlue);
      await tester.tap(date);
      await tester.pumpAndSettle();
      expect(find.text('Selecionar data'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Fechar formulário'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.text('Excluir venda?'), findsOneWidget);
      await tester.tap(find.text('Não'));
      await tester.pumpAndSettle();
      expect((await firestore.doc('sales/sale').get()).exists, isTrue);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sim, excluir'));
      await tester.pumpAndSettle();
      expect((await firestore.doc('sales/sale').get()).exists, isFalse);
      expect(find.text('Excluir venda?'), findsNothing);
    },
  );
}

Color? _buttonBackground(WidgetTester tester, Finder button) => tester
    .widget<Material>(
      find.descendant(of: button, matching: find.byType(Material)).first,
    )
    .color;

void _expectSaleFormColors(
  WidgetTester tester, {
  required String title,
  required String employee,
  required String employeeColor,
  required String method,
}) {
  expect(tester.widget<Text>(find.text(title)).style?.color, recordsBlue);
  final name = find.text(employee);
  expect(
    tester.widget<Text>(name).style?.color,
    employeeAccent(employeeColor, surface: recordsBlueSurface),
  );
  final employeeBlock = find.ancestor(
    of: name,
    matching: find.byType(Container),
  );
  expect(
    tester.widget<Container>(employeeBlock.first).color,
    recordsBlueSurface,
  );
  final amount = find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        widget.decoration?.labelText == 'Valor total da venda',
  );
  final decoration = tester.widget<TextField>(amount).decoration;
  expect(decoration?.fillColor, recordsBlueSurface);
  expect(decoration?.prefixStyle?.color, recordsBlue);
  final editableAmount = tester.widget<EditableText>(
    find.descendant(of: amount, matching: find.byType(EditableText)),
  );
  expect(editableAmount.cursorColor, recordsBlue);
  final chip = tester.widget<ChoiceChip>(
    find.widgetWithText(ChoiceChip, method),
  );
  expect(chip.selected, isTrue);
  expect(chip.selectedColor, recordsBlueSurface);
  expect(chip.labelStyle?.color, recordsInk);
  expect(chip.checkmarkColor, recordsBlue);
}

Finder _greeting(String name) => find.byWidgetPredicate(
  (widget) => widget is Text && widget.textSpan?.toPlainText() == 'Olá, $name',
);

void _expectBlueDateButton(WidgetTester tester) {
  final frame = find.ancestor(
    of: find.text('Alterar data'),
    matching: find.byWidgetPredicate(
      (widget) => widget is Material && widget.shape is RoundedRectangleBorder,
    ),
  );
  final button = tester.widget<Material>(frame.first);
  expect(button.color, recordsBlueSurface);
  expect((button.shape! as RoundedRectangleBorder).side.color, recordsBlue);
  expect(
    tester.widget<Icon>(find.byIcon(Icons.calendar_month_outlined)).color,
    recordsBlue,
  );
}

Future<void> _pumpApp(
  WidgetTester tester,
  FakeFirebaseFirestore firestore, {
  String employeeId = 'one',
  String secondName = 'Bia Costa',
  String secondColor = '#883300',
  Future<void>? waitForEarlierDay,
  SaleRepository? repository,
  List<SaleRecord>? salesOverride,
}) async {
  final sales = repository ?? SaleRepository(firestore);
  final calendar = StoreCalendar(now: () => testInstant);
  final service = SalesRecordsService(
    calendar: calendar,
    watchSales: (start, end) async* {
      if (end.isBefore(testInstant)) await waitForEarlierDay;
      if (salesOverride == null) {
        yield* sales.watchSoldBetween(start, end);
      } else {
        yield RecordsSnapshot(salesOverride, isFromCache: true);
      }
    },
    watchEmployees: () => Stream.value(
      RecordsSnapshot([
        const EmployeeRecord(
          id: 'one',
          name: 'Ana Lima',
          shortName: 'Ana',
          color: '#006600',
          active: true,
        ),
        EmployeeRecord(
          id: 'two',
          name: secondName,
          shortName: 'Bia',
          color: secondColor,
        ),
      ], isFromCache: false),
    ),
    watchPaymentMethods: () =>
        Stream.value(const RecordsSnapshot(testMethods, isFromCache: false)),
  );
  await tester.pumpWidget(
    MyApp(
      home: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) =>
                SalesRecordsCubit(service, TestColumnOrderPreferences())
                  ..initialize(),
          ),
          BlocProvider(
            create: (_) =>
                SaleActionsCubit(SaleMutationService(sales, calendar)),
          ),
        ],
        child: SalesRecordsScreen(verifiedEmployeeId: employeeId),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _StagedSaleRepository extends SaleRepository {
  _StagedSaleRepository(super.firestore, this.createEvents, this.updateEvents);

  final Stream<SaleWriteStage> createEvents;
  final Stream<SaleWriteStage> updateEvents;

  @override
  Stream<SaleWriteStage> createSale(
    NewSaleIdentity identity,
    String employeeId,
    SaleDraft draft,
  ) => createEvents;

  @override
  Stream<SaleWriteStage> updateSale(
    SaleRecord original,
    SaleDraft draft, {
    DateTime? correctedSoldAt,
  }) => updateEvents;
}
