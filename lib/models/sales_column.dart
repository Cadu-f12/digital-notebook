import 'payment_method_record.dart';
import 'sale_record.dart';

class SalesColumn {
  const SalesColumn({
    required this.id,
    required this.method,
    required this.sales,
  });

  final String id;
  final PaymentMethodRecord? method;
  final List<SaleRecord> sales;
}
