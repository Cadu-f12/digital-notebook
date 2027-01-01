import 'dart:async';

import 'package:digital_notebook/models/payment_method_record.dart';
import 'package:digital_notebook/models/records_access_denied_exception.dart';
import 'package:digital_notebook/models/records_snapshot.dart';
import 'package:digital_notebook/models/reporting.dart';
import 'package:digital_notebook/models/sale_draft.dart';
import 'package:digital_notebook/models/sale_record.dart';
import 'package:digital_notebook/services/reporting_service.dart';
import 'package:digital_notebook/services/sale_mutation_service.dart';
import 'package:digital_notebook/services/store_calendar.dart';
import 'package:digital_notebook/views/cubits/controllers/reporting_cubit.dart';
import 'package:digital_notebook/views/cubits/states/reporting_state.dart';
import 'package:digital_notebook/views/widgets/sales_records_format.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/sales_records_fixtures.dart';

const _people = RecordsSnapshot(testEmployees, isFromCache: false);
const _methods = RecordsSnapshot([
  PaymentMethodRecord(
    id: 'card',
    name: 'Cartão',
    active: true,
    commissionRate: 100,
    operationFeeRate: 400,
  ),
  PaymentMethodRecord(
    id: 'legacy',
    name: 'Vale antigo',
    active: false,
    commissionRate: 100,
  ),
  PaymentMethodRecord(
    id: 'cash',
    name: 'Dinheiro',
    active: true,
    commissionRate: 0,
  ),
], isFromCache: false);

ReportingService _service({
  Stream<RecordsSnapshot<SaleRecord>> Function(DateTime, DateTime)? watchSales,
}) => ReportingService(
  calendar: StoreCalendar(now: () => testInstant),
  watchSoldBetween: watchSales ?? (_, _) => const Stream.empty(),
  watchEmployees: () => Stream.value(_people),
  watchPaymentMethods: () => Stream.value(_methods),
  watchEmployeeHistory: (id) => Stream.value(id == 'one'),
);

void main() {
  test(
    'Uses exclusive Sao Paulo boundaries for periods and selected-day ranges',
    () {
      final utcBounds = <ReportDateRange>[];
      final service = _service(
        watchSales: (start, end) {
          utcBounds.add((start: start, end: end));
          return const Stream.empty();
        },
      );
      final january = DateTime.utc(2027, 1, 1);
      for (final period in ReportPeriod.values) {
        service.watchSales(period.rangeFor(january));
      }
      expect(utcBounds, [
        (start: DateTime.utc(2027, 1, 1, 3), end: DateTime.utc(2027, 1, 2, 3)),
        (start: DateTime.utc(2027, 1, 1, 3), end: DateTime.utc(2027, 2, 1, 3)),
        (start: DateTime.utc(2027, 1, 1, 3), end: DateTime.utc(2028, 1, 1, 3)),
      ]);
      final ranges = service.selectedRanges({
        DateTime.utc(2018, 11, 4),
        DateTime.utc(2018, 11, 3),
        DateTime.utc(2018, 12, 1),
      });
      expect(ranges, [
        (start: DateTime.utc(2018, 11, 3), end: DateTime.utc(2018, 11, 5)),
        (start: DateTime.utc(2018, 12, 1), end: DateTime.utc(2018, 12, 2)),
      ]);
      service.watchSales(ranges.first);
      expect(utcBounds.last, (
        start: DateTime.utc(2018, 11, 3, 3),
        end: DateTime.utc(2018, 11, 5, 2),
      ));
    },
  );

  test(
    'Deduplicates sales and rounds current fees and commissions per method',
    () {
      final service = _service();
      final sale = testSale(id: 'first', grossAmount: 67);
      final sales = [
        RecordsSnapshot([
          sale,
          testSale(id: 'second', grossAmount: 67),
          testSale(id: 'third', method: 'legacy', grossAmount: 50),
          testSale(id: 'other', employee: 'two', grossAmount: 700),
        ], isFromCache: false),
        RecordsSnapshot([sale], isFromCache: false),
      ];
      final report = service.report(
        sales: sales,
        employees: _people,
        methods: _methods,
        selectableEmployees: testEmployees,
        employeeId: 'one',
        pending: false,
      );
      expect(report.gross, BigInt.from(184));
      expect(report.employees.single.share, 1);
      final card = report.payments.singleWhere(
        (payment) => payment.id == 'card',
      );
      expect(card.fee, BigInt.from(5));
      expect(card.net, BigInt.from(129));
      expect(
        report.payments.singleWhere((payment) => payment.id == 'legacy').fee,
        isNull,
      );

      final first = DateTime.utc(2026, 12, 30);
      final noSales = DateTime.utc(2027, 1, 2);
      final days = service.dailyPayRows(
        {noSales, first},
        {first: '1,50', noSales: '0'},
      );
      expect(days.map((row) => row.day), [first, noSales]);
      final totals = service.commission(
        sales: sales,
        employees: _people,
        methods: _methods,
        employeeId: 'one',
        days: days,
        pending: false,
      );
      expect(totals.commission, BigInt.from(2));
      expect(totals.dailyPay, BigInt.from(150));
      expect(totals.payable, BigInt.from(152));
      expect(totals.partial, isFalse);

      final updated = service.commission(
        sales: sales,
        employees: _people,
        methods: const RecordsSnapshot([
          PaymentMethodRecord(
            id: 'card',
            name: 'Cartão',
            active: true,
            commissionRate: 300,
          ),
        ], isFromCache: false),
        employeeId: 'one',
        days: service.dailyPayRows(
          {first, noSales},
          {first: '1,50', noSales: '-1,00'},
        ),
        pending: false,
      );
      expect(updated.commission, BigInt.from(4));
      expect(updated.payable, BigInt.from(154));
      expect(updated.partial, isTrue);
      expect(
        updated.payments
            .singleWhere((payment) => payment.id == 'legacy')
            .commission,
        isNull,
      );
    },
  );

  test(
    'Marks invalid fees and cached or pending results without guessing a zero',
    () {
      final service = _service();
      ReportTotals report(List<RecordsSnapshot<SaleRecord>> sales) =>
          service.report(
            sales: sales,
            employees: _people,
            methods: const RecordsSnapshot([
              PaymentMethodRecord(
                id: 'card',
                name: 'Cartão',
                active: true,
                invalidOperationFeeRate: true,
              ),
            ], isFromCache: false),
            selectableEmployees: testEmployees,
            employeeId: null,
            pending: false,
          );
      final unknown = report(const [RecordsSnapshot([], isFromCache: true)]);
      expect(unknown.unavailable, isTrue);
      final confirmed = report(const [RecordsSnapshot([], isFromCache: false)]);
      expect(confirmed.unavailable, isFalse);
      final cached = report([
        RecordsSnapshot([testSale(pending: true)], isFromCache: true),
      ]);
      expect(cached.partial, isTrue);
      expect(cached.hasIncompleteFees, isTrue);
      expect(cached.payments.single.fee, isNull);
      expect(cached.gross, BigInt.from(4990));
      final record = testSale();
      final edit = EditSale(
        record,
        SaleDraft(
          productName: 'Bolsa',
          quantity: 1,
          grossAmount: 4990,
          paymentMethodId: 'card',
          day: DateTime.utc(2027, 1, 1),
        ),
      );
      expect(
        service.hasPendingChanges(
          [edit],
          [ReportPeriod.day.rangeFor(DateTime.utc(2027, 1, 1))],
          'one',
        ),
        isTrue,
      );
      expect(
        service.hasPendingChanges(
          [DeleteSale(record)],
          [ReportPeriod.day.rangeFor(DateTime.utc(2026, 12, 30))],
          'two',
        ),
        isFalse,
      );
    },
  );

  test(
    'Keeps large monetary totals exact and formats fractional rates in pt-BR',
    () {
      final service = _service();
      final totals = service.report(
        sales: [
          RecordsSnapshot([
            testSale(id: 'first', grossAmount: 9223372036854775807),
            testSale(id: 'second', grossAmount: 9223372036854775807),
          ], isFromCache: false),
        ],
        employees: _people,
        methods: _methods,
        selectableEmployees: testEmployees,
        employeeId: null,
        pending: false,
      );
      expect(formatBrlCents(totals.gross), r'R$ 184.467.440.737.095.516,14');
      expect(formatBasisPoints(425), '4,25%');
      expect(formatBasisPoints(450), '4,5%');
      expect(formatBasisPoints(400), '4%');
    },
  );

  test('Calculation isolates per-employee drafts and drops them when dates are cleared', () async {
    final cubit = ReportingCubit(
      _service(
        watchSales: (_, _) =>
            Stream.value(const RecordsSnapshot([], isFromCache: false)),
      ),
    );
    addTearDown(cubit.close);
    cubit.setVisible(true);
    cubit.openCalculation();
    final day = DateTime.utc(2026, 12, 30);
    cubit.toggleDay(day);
    cubit.selectCommissionEmployee('one');
    cubit.setDailyPay(day, '0');
    cubit.selectCommissionEmployee('two');
    expect(cubit.state.calculation?.days.single.input, '');
    cubit.setDailyPay(day, '55,00');
    cubit.selectCommissionEmployee('one');
    expect(cubit.state.calculation?.days.single.input, '0');
    cubit.toggleDay(day);
    cubit.toggleDay(day);
    expect(cubit.state.calculation?.days.single.input, '');
    cubit.clearDays();
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.calculation?.totals?.payable, BigInt.zero);
    expect(cubit.state.calculation?.days, isEmpty);
  });

  test(
    'Refreshes cached totals and discards results after an access denial',
    () async {
      final first = StreamController<RecordsSnapshot<SaleRecord>>();
      final next = StreamController<RecordsSnapshot<SaleRecord>>();
      final service = _service(
        watchSales: (start, _) => start.day == 30 ? first.stream : next.stream,
      );
      final cubit = ReportingCubit(service);
      addTearDown(() async {
        await cubit.close();
        await first.close();
        await next.close();
      });
      cubit.setVisible(true);
      first.add(RecordsSnapshot([testSale(pending: true)], isFromCache: true));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.report?.partial, isTrue);
      first.add(RecordsSnapshot([testSale()], isFromCache: false));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.report?.partial, isFalse);
      cubit.stepPeriod(1);
      expect(cubit.state.report, isNull);
      first.add(
        RecordsSnapshot([testSale(grossAmount: 8000)], isFromCache: false),
      );
      next.add(const RecordsSnapshot([], isFromCache: false));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.report?.gross, BigInt.zero);
      next.addError(const RecordsAccessDeniedException());
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.status, ReportingStatus.accessDenied);
      expect(cubit.state.report, isNull);
      expect(cubit.state.employees, isEmpty);
    },
  );
}
