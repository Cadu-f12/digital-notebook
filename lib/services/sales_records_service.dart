import 'dart:async';

import '../models/daily_sales.dart';
import '../models/employee_record.dart';
import '../models/payment_method_record.dart';
import '../models/records_snapshot.dart';
import '../models/sale_record.dart';
import '../models/sales_column.dart';
import 'store_calendar.dart';

class SalesRecordsService {
  SalesRecordsService({
    required this.calendar,
    required this._watchSales,
    required this._watchEmployees,
    required this._watchPaymentMethods,
  });

  final StoreCalendar calendar;
  final Stream<RecordsSnapshot<SaleRecord>> Function(DateTime, DateTime)
  _watchSales;
  final Stream<RecordsSnapshot<EmployeeRecord>> Function() _watchEmployees;
  final Stream<RecordsSnapshot<PaymentMethodRecord>> Function()
  _watchPaymentMethods;

  Stream<DailySales> watchDay(DateTime day) {
    final range = calendar.rangeFor(day);
    return Stream.multi((listener) {
      RecordsSnapshot<SaleRecord>? sales;
      RecordsSnapshot<EmployeeRecord>? employees;
      RecordsSnapshot<PaymentMethodRecord>? methods;
      var remainingStreams = 3;

      void emitDay() {
        final saleSnapshot = sales;
        final employeeSnapshot = employees;
        final methodSnapshot = methods;
        if (saleSnapshot == null ||
            employeeSnapshot == null ||
            methodSnapshot == null) {
          return;
        }
        listener.add(_assemble(saleSnapshot, employeeSnapshot, methodSnapshot));
      }

      void onDone() {
        if (--remainingStreams == 0) listener.close();
      }

      final subscriptions = [
        _watchSales(range.start, range.end).listen(
          (snapshot) {
            sales = snapshot;
            emitDay();
          },
          onError: listener.addError,
          onDone: onDone,
        ),
        _watchEmployees().listen(
          (snapshot) {
            employees = snapshot;
            emitDay();
          },
          onError: listener.addError,
          onDone: onDone,
        ),
        _watchPaymentMethods().listen(
          (snapshot) {
            methods = snapshot;
            emitDay();
          },
          onError: listener.addError,
          onDone: onDone,
        ),
      ];
      listener.onCancel = () async {
        await Future.wait(
          subscriptions.map((subscription) => subscription.cancel()),
        );
      };
    });
  }

  DailySales _assemble(
    RecordsSnapshot<SaleRecord> sales,
    RecordsSnapshot<EmployeeRecord> employees,
    RecordsSnapshot<PaymentMethodRecord> methods,
  ) {
    final salesByMethod = <String, List<SaleRecord>>{};
    for (final sale in sales.records) {
      (salesByMethod[sale.paymentMethodId] ??= []).add(sale);
    }
    final methodById = {
      for (final method in methods.records) method.id: method,
    };
    final shownIds = {
      for (final method in methods.records)
        if (method.active) method.id,
      ...salesByMethod.keys,
    };
    final columns =
        [
          for (final id in shownIds)
            SalesColumn(
              id: id,
              method: methodById[id],
              sales: salesByMethod[id] ?? const [],
            ),
        ]..sort((first, second) {
          final byName = (first.method?.name ?? '').toLowerCase().compareTo(
            (second.method?.name ?? '').toLowerCase(),
          );
          return byName == 0 ? first.id.compareTo(second.id) : byName;
        });
    for (final columnSales in salesByMethod.values) {
      columnSales.sort((first, second) {
        final byTime = first.soldAt.compareTo(second.soldAt);
        return byTime == 0 ? first.id.compareTo(second.id) : byTime;
      });
    }

    return DailySales(
      columns: columns,
      paymentMethods: methods.records,
      employees: {
        for (final employee in employees.records) employee.id: employee,
      },
      isFromCache:
          sales.isFromCache || employees.isFromCache || methods.isFromCache,
      salesAreFromCache: sales.isFromCache,
      invalidDocumentCount:
          sales.invalidDocumentCount +
          employees.invalidDocumentCount +
          methods.invalidDocumentCount,
    );
  }
}

List<SalesColumn> orderSalesColumns(
  List<SalesColumn> columns,
  List<String> savedOrder,
) {
  final byId = {for (final column in columns) column.id: column};
  return [for (final id in savedOrder) ?byId.remove(id), ...byId.values];
}

List<String> moveSalesColumn({
  required List<String> savedOrder,
  required List<String> visibleIds,
  required String sourceId,
  required String targetId,
}) {
  final from = visibleIds.indexOf(sourceId);
  final to = visibleIds.indexOf(targetId);
  if (from < 0 || to < 0 || from == to) return savedOrder;

  final moved = [...visibleIds]
    ..removeAt(from)
    ..insert(to, sourceId);
  final visible = visibleIds.toSet();
  final allIds = {...savedOrder, ...visibleIds};
  var next = 0;
  return [
    for (final id in allIds)
      if (visible.contains(id)) moved[next++] else id,
  ];
}
