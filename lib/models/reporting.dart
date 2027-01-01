import 'employee_record.dart';
import 'payment_method_record.dart';

typedef ReportDateRange = ({DateTime start, DateTime end});

enum ReportPeriod {
  day,
  month,
  year;

  static const firstYear = 1;
  static const lastYear = 9998;

  DateTime startOf(DateTime date) => switch (this) {
    day => DateTime.utc(date.year, date.month, date.day),
    month => DateTime.utc(date.year, date.month),
    year => DateTime.utc(date.year),
  };

  DateTime step(DateTime start, int offset) => switch (this) {
    day => DateTime.utc(start.year, start.month, start.day + offset),
    month => DateTime.utc(start.year, start.month + offset),
    year => DateTime.utc(start.year + offset),
  };

  ReportDateRange rangeFor(DateTime date) {
    final start = startOf(date);
    return (start: start, end: step(start, 1));
  }
}

class PaymentTotals {
  const PaymentTotals({
    required this.id,
    required this.method,
    required this.gross,
    required this.hasUnavailableFee,
    this.fee,
    this.net,
    this.commission,
  });

  final String id;
  final PaymentMethodRecord? method;
  final BigInt gross;
  final bool hasUnavailableFee;
  final BigInt? fee;
  final BigInt? net;
  final BigInt? commission;
}

class EmployeeTotals {
  const EmployeeTotals(this.employee, this.gross, this.share);

  final EmployeeRecord? employee;
  final BigInt gross;
  final double share;
}

class ReportTotals {
  const ReportTotals({
    required this.gross,
    required this.payments,
    required this.employees,
    required this.partial,
    required this.unavailable,
    required this.hasIncompleteFees,
  });

  final BigInt gross;
  final List<PaymentTotals> payments;
  final List<EmployeeTotals> employees;
  final bool partial;
  final bool unavailable;
  final bool hasIncompleteFees;
}

typedef DailyPay = ({DateTime day, String input, BigInt? amount});

class CommissionTotals {
  const CommissionTotals({
    required this.gross,
    required this.payments,
    required this.dailyPay,
    required this.commission,
    required this.payable,
    required this.salesPartial,
    required this.partial,
    required this.unavailable,
  });

  final BigInt gross;
  final List<PaymentTotals> payments;
  final BigInt dailyPay;
  final BigInt commission;
  final BigInt payable;
  final bool salesPartial;
  final bool partial;
  final bool unavailable;
}
