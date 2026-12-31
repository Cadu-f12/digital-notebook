import 'employee_record.dart';
import 'payment_method_record.dart';
import 'sales_column.dart';

class DailySales {
  const DailySales({
    required this.columns,
    required this.employees,
    required this.paymentMethods,
    required this.isFromCache,
    required this.salesAreFromCache,
    required this.invalidDocumentCount,
  });

  final List<SalesColumn> columns;
  final Map<String, EmployeeRecord> employees;
  final List<PaymentMethodRecord> paymentMethods;
  final bool isFromCache;
  final bool salesAreFromCache;
  final int invalidDocumentCount;
}
