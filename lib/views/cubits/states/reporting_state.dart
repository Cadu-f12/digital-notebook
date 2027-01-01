import '../../../models/employee_record.dart';
import '../../../models/reporting.dart';

enum ReportingStatus { loading, ready, failed, accessDenied }

class ReportingState {
  const ReportingState({
    required this.period,
    required this.date,
    this.employeeId,
    this.employees = const [],
    this.status = ReportingStatus.loading,
    this.report,
    this.calculation,
  });

  final ReportPeriod period;
  final DateTime date;
  final String? employeeId;
  final List<EmployeeRecord> employees;
  final ReportingStatus status;
  final ReportTotals? report;
  final CommissionState? calculation;
}

class CommissionState {
  const CommissionState({
    required this.employeeId,
    required this.days,
    required this.dailyPay,
    required this.totals,
  });

  final String? employeeId;
  final List<DailyPay> days;
  final BigInt dailyPay;
  final CommissionTotals? totals;
}
