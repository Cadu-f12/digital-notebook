import 'dart:async';

import 'package:digital_notebook/models/records_access_denied_exception.dart';
import 'package:digital_notebook/models/records_snapshot.dart';
import 'package:digital_notebook/models/sale_record.dart';
import 'package:digital_notebook/services/sales_records_service.dart';
import 'package:digital_notebook/services/store_calendar.dart';
import 'package:digital_notebook/views/cubits/controllers/sales_records_cubit.dart';
import 'package:digital_notebook/views/cubits/states/sales_records_states.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/sales_records_fixtures.dart';

void main() {
  test('Calendar day boundaries follow the store time zone', () {
    final calendar = StoreCalendar(
      now: () => DateTime.utc(2026, 12, 31, 2, 59),
    );
    expect(calendar.today(), DateTime.utc(2026, 12, 30));
    expect(
      calendar.dayAt(DateTime.utc(2026, 12, 31, 3)),
      DateTime.utc(2026, 12, 31),
    );

    final range = calendar.rangeFor(calendar.today());
    expect(range.start, DateTime.utc(2026, 12, 30, 3));
    expect(range.end, DateTime.utc(2026, 12, 31, 3));
  });

  test('Changing the selected day starts and renders another query', () async {
    final cubit = SalesRecordsCubit(
      testService(sales: [testSale()]),
      TestColumnOrderPreferences(),
    );
    addTearDown(cubit.close);
    final initial = cubit.stream.firstWhere(
      (state) => state is SalesRecordsReady,
    );
    await cubit.initialize();
    await initial;
    final selected = DateTime.utc(2026, 12, 29);
    final next = cubit.stream.firstWhere(
      (state) => state is SalesRecordsReady && state.day == selected,
    );
    await cubit.selectDay(selected);
    expect((await next as SalesRecordsReady).columns.first.sales, isEmpty);
  });

  test(
    'The ledger includes all sellers and only relevant payment methods',
    () async {
      final day = DateTime.utc(2026, 12, 30);
      final service = testService(
        sales: [
          testSale(id: 'later', employee: 'two'),
          testSale(id: 'historical', method: 'legacy'),
          testSale(id: 'at-start', soldAt: day.add(const Duration(hours: 3))),
          testSale(id: 'next-day', soldAt: day.add(const Duration(hours: 27))),
        ],
      );
      final ledger = await service.watchDay(day).first;
      expect(ledger.columns.map((column) => column.id), [
        'card',
        'cash',
        'legacy',
      ]);
      expect(ledger.columns.first.sales.map((sale) => sale.id), [
        'at-start',
        'later',
      ]);
      expect(ledger.columns.first.sales.map((sale) => sale.employeeId), [
        'one',
        'two',
      ]);
      expect(ledger.columns[1].sales, isEmpty);
      expect(ledger.columns.last.method!.active, isFalse);
      expect(ledger.employees['two']?.name, 'Bia Costa');
    },
  );

  test('Reordering preserves slots for payment methods hidden on the day', () {
    expect(
      moveSalesColumn(
        savedOrder: ['card', 'legacy', 'cash'],
        visibleIds: ['card', 'cash', 'new'],
        sourceId: 'new',
        targetId: 'card',
      ),
      ['new', 'legacy', 'card', 'cash'],
    );
  });

  test('Column order is saved and restored by a new Cubit', () async {
    final preferences = TestColumnOrderPreferences(['card', 'legacy', 'cash']);
    final service = testService();
    final first = SalesRecordsCubit(service, preferences);
    addTearDown(first.close);
    final firstReady = first.stream.firstWhere(
      (state) => state is SalesRecordsReady,
    );
    await first.initialize();
    await firstReady;
    await first.reorderColumns('cash', 'card');
    expect(preferences.saved, ['cash', 'legacy', 'card']);
    expect(preferences.writes, 1);

    final reopened = SalesRecordsCubit(service, preferences);
    addTearDown(reopened.close);
    final ready = reopened.stream.firstWhere(
      (state) => state is SalesRecordsReady,
    );
    await reopened.initialize();
    final state = await ready as SalesRecordsReady;
    expect(state.columns.map((column) => column.id), ['cash', 'card']);
  });

  test(
    'Metadata updates clear pending writes and denied access clears data',
    () async {
      final snapshots = StreamController<RecordsSnapshot<SaleRecord>>();
      addTearDown(snapshots.close);
      final cubit = SalesRecordsCubit(
        testService(watchSales: (_, _) => snapshots.stream),
        TestColumnOrderPreferences(),
      );
      addTearDown(cubit.close);
      await cubit.initialize();

      final cached = cubit.stream
          .where((state) => state is SalesRecordsReady)
          .cast<SalesRecordsReady>()
          .first;
      snapshots.add(
        RecordsSnapshot([testSale(pending: true)], isFromCache: true),
      );
      final cachedDay = await cached;
      expect(cachedDay.sales.salesAreFromCache, isTrue);
      expect(cachedDay.columns.first.sales.single.hasPendingWrites, isTrue);

      final server = cubit.stream
          .where((state) => state is SalesRecordsReady)
          .cast<SalesRecordsReady>()
          .first;
      snapshots.add(RecordsSnapshot([testSale()], isFromCache: false));
      final serverDay = await server;
      expect(serverDay.sales.salesAreFromCache, isFalse);
      expect(serverDay.columns.first.sales.single.hasPendingWrites, isFalse);

      final denied = cubit.stream
          .where((state) => state is SalesRecordsFailed)
          .cast<SalesRecordsFailed>()
          .first;
      snapshots.addError(const RecordsAccessDeniedException());
      expect((await denied).accessDenied, isTrue);
    },
  );
}
