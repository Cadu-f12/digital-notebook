import '../models/employee_record.dart';
import '../models/payment_method_record.dart';
import '../models/records_snapshot.dart';
import '../models/reporting.dart';
import '../models/sale_record.dart';
import 'money.dart';
import 'sale_mutation_service.dart';
import 'store_calendar.dart';

class ReportingService {
  ReportingService({
    required this.calendar,
    required this._watchSoldBetween,
    required this.watchEmployees,
    required this.watchPaymentMethods,
    required this.watchEmployeeHistory,
  });

  final StoreCalendar calendar;
  final Stream<RecordsSnapshot<SaleRecord>> Function(DateTime, DateTime)
  _watchSoldBetween;
  final Stream<RecordsSnapshot<EmployeeRecord>> Function() watchEmployees;
  final Stream<RecordsSnapshot<PaymentMethodRecord>> Function()
  watchPaymentMethods;
  final Stream<bool> Function(String) watchEmployeeHistory;

  Stream<RecordsSnapshot<SaleRecord>> watchSales(ReportDateRange range) {
    final instants = calendar.rangeFor(range.start, endDay: range.end);
    return _watchSoldBetween(instants.start, instants.end);
  }

  List<ReportDateRange> selectedRanges(Set<DateTime> dates) {
    final sorted = dates.toList()..sort();
    final ranges = <ReportDateRange>[];
    for (final day in sorted) {
      final next = ReportPeriod.day.step(day, 1);
      if (ranges.isNotEmpty && ranges.last.end == day) {
        ranges.last = (start: ranges.last.start, end: next);
      } else {
        ranges.add((start: day, end: next));
      }
    }
    return ranges;
  }

  List<DailyPay> dailyPayRows(
    Set<DateTime> days,
    Map<DateTime, String> inputs,
  ) {
    return [
      for (final day in days.toList()..sort())
        (
          day: day,
          input: inputs[day] ?? '',
          amount: parseBrlCents(inputs[day] ?? ''),
        ),
    ];
  }

  BigInt totalDailyPay(List<DailyPay> days) =>
      days.fold(BigInt.zero, (sum, day) => sum + (day.amount ?? BigInt.zero));

  ReportTotals report({
    required List<RecordsSnapshot<SaleRecord>> sales,
    required RecordsSnapshot<EmployeeRecord> employees,
    required RecordsSnapshot<PaymentMethodRecord> methods,
    required List<EmployeeRecord> selectableEmployees,
    required String? employeeId,
    required bool pending,
  }) {
    final totals = _groupSales(sales, employeeId);
    final payments = _paymentTotals(
      totals.byMethod,
      methods.records,
      includeAll: true,
    );
    final matchingIds = employeeId != null
        ? [employeeId]
        : totals.byEmployee.isEmpty
        ? selectableEmployees.map((employee) => employee.id)
        : totals.byEmployee.keys;
    final people = {
      for (final employee in employees.records) employee.id: employee,
    };
    final sortedIds = matchingIds.toList()
      ..sort(
        (left, right) => (people[left]?.name ?? left).compareTo(
          people[right]?.name ?? right,
        ),
      );
    final incompleteFees = payments.any((payment) => payment.hasUnavailableFee);
    return ReportTotals(
      gross: totals.gross,
      payments: payments,
      employees: [
        for (final id in sortedIds)
          EmployeeTotals(
            people[id],
            totals.byEmployee[id] ?? BigInt.zero,
            totals.gross == BigInt.zero
                ? 0
                : (totals.byEmployee[id] ?? BigInt.zero) / totals.gross,
          ),
      ],
      partial:
          totals.partial ||
          pending ||
          _incomplete(employees) ||
          _incomplete(methods) ||
          incompleteFees ||
          sortedIds.any((id) => !people.containsKey(id)),
      unavailable: totals.unavailable,
      hasIncompleteFees: incompleteFees,
    );
  }

  CommissionTotals commission({
    required List<RecordsSnapshot<SaleRecord>> sales,
    required RecordsSnapshot<EmployeeRecord> employees,
    required RecordsSnapshot<PaymentMethodRecord> methods,
    required String employeeId,
    required List<DailyPay> days,
    required bool pending,
  }) {
    final totals = _groupSales(sales, employeeId);
    final payments = _paymentTotals(
      totals.byMethod,
      methods.records,
      includeAll: false,
    );
    var commission = BigInt.zero;
    var missingRate = false;
    for (final payment in payments) {
      final amount = payment.commission;
      if (amount != null) {
        commission += amount;
      } else if (payment.gross > BigInt.zero) {
        missingRate = true;
      }
    }
    final daily = totalDailyPay(days);
    final salesPartial =
        days.isNotEmpty &&
        (totals.partial ||
            pending ||
            _incomplete(employees) ||
            !employees.records.any((employee) => employee.id == employeeId) ||
            _incomplete(methods) ||
            missingRate);
    return CommissionTotals(
      gross: totals.gross,
      payments: payments,
      dailyPay: daily,
      commission: commission,
      payable: daily + commission,
      salesPartial: salesPartial,
      partial: salesPartial || days.any((day) => day.amount == null),
      unavailable: totals.unavailable,
    );
  }

  bool hasPendingChanges(
    Iterable<SaleChange> changes,
    Iterable<ReportDateRange> ranges,
    String? employeeId,
  ) {
    bool includes(String id, DateTime day) =>
        (employeeId == null || employeeId == id) &&
        ranges.any(
          (range) => !day.isBefore(range.start) && day.isBefore(range.end),
        );

    return changes.any(
      (change) => switch (change) {
        CreateSale(:final identity, :final employeeId) => includes(
          employeeId,
          calendar.dayAt(identity.soldAt),
        ),
        EditSale(:final original, :final draft) =>
          includes(original.employeeId, calendar.dayAt(original.soldAt)) ||
              (draft.day != null && includes(original.employeeId, draft.day!)),
        DeleteSale(:final original) => includes(
          original.employeeId,
          calendar.dayAt(original.soldAt),
        ),
      },
    );
  }

  bool _incomplete<T>(RecordsSnapshot<T> snapshot) =>
      snapshot.isFromCache || snapshot.invalidDocumentCount != 0;

  _SalesGroups _groupSales(
    List<RecordsSnapshot<SaleRecord>> snapshots,
    String? employeeId,
  ) {
    final groups = _SalesGroups();
    final sales = {
      for (final snapshot in snapshots)
        for (final sale in snapshot.records) sale.id: sale,
    };
    var uncertain = false;
    for (final snapshot in snapshots) {
      uncertain |= _incomplete(snapshot);
    }
    groups.partial = uncertain;
    for (final sale in sales.values) {
      if (employeeId != null && sale.employeeId != employeeId) continue;
      final amount = BigInt.from(sale.grossAmount);
      groups.gross += amount;
      groups.byEmployee.update(
        sale.employeeId,
        (gross) => gross + amount,
        ifAbsent: () => amount,
      );
      groups.byMethod.update(
        sale.paymentMethodId,
        (gross) => gross + amount,
        ifAbsent: () => amount,
      );
      groups.partial |= sale.hasPendingWrites;
    }
    groups.unavailable = groups.byEmployee.isEmpty && uncertain;
    return groups;
  }

  List<PaymentTotals> _paymentTotals(
    Map<String, BigInt> gross,
    List<PaymentMethodRecord> methods, {
    required bool includeAll,
  }) {
    final byId = {for (final method in methods) method.id: method};
    final ids =
        {
          for (final method in methods)
            if (includeAll || method.active) method.id,
          ...gross.keys,
        }.toList()..sort((left, right) {
          final byName = (byId[left]?.name ?? left).toLowerCase().compareTo(
            (byId[right]?.name ?? right).toLowerCase(),
          );
          return byName == 0 ? left.compareTo(right) : byName;
        });
    return ids.map((id) {
      final method = byId[id];
      final amount = gross[id] ?? BigInt.zero;
      final unavailableFee = method == null || method.invalidOperationFeeRate;
      final feeRate = method?.operationFeeRate ?? 0;
      final commissionRate = method?.commissionRate;
      final fee = unavailableFee || feeRate == 0
          ? null
          : _applyRate(amount, feeRate);
      return PaymentTotals(
        id: id,
        method: method,
        gross: amount,
        hasUnavailableFee: unavailableFee,
        fee: fee,
        net: fee == null ? null : amount - fee,
        commission: commissionRate == null
            ? null
            : _applyRate(amount, commissionRate),
      );
    }).toList();
  }

  BigInt _applyRate(BigInt gross, int rate) =>
      (gross * BigInt.from(rate) + BigInt.from(5000)) ~/ BigInt.from(10000);
}

class _SalesGroups {
  BigInt gross = BigInt.zero;
  final byEmployee = <String, BigInt>{};
  final byMethod = <String, BigInt>{};
  bool partial = false;
  bool unavailable = false;
}
