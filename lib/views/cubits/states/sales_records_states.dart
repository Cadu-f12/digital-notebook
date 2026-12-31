import '../../../models/daily_sales.dart';
import '../../../models/sales_column.dart';

sealed class SalesRecordsState {
  const SalesRecordsState(this.day);

  final DateTime day;
}

final class SalesRecordsLoading extends SalesRecordsState {
  const SalesRecordsLoading(super.day);
}

final class SalesRecordsReady extends SalesRecordsState {
  const SalesRecordsReady(
    super.day, {
    required this.sales,
    required this.columns,
    required this.columnOrderSaveFailed,
  });

  final DailySales sales;
  final List<SalesColumn> columns;
  final bool columnOrderSaveFailed;
}

final class SalesRecordsFailed extends SalesRecordsState {
  const SalesRecordsFailed(super.day, {required this.accessDenied});

  final bool accessDenied;
}
