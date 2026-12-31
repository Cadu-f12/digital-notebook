import 'package:digital_notebook/models/employee_record.dart';
import 'package:digital_notebook/models/payment_method_record.dart';
import 'package:digital_notebook/models/records_snapshot.dart';
import 'package:digital_notebook/models/sale_record.dart';
import 'package:digital_notebook/repositories/column_order_preferences.dart';
import 'package:digital_notebook/services/sales_records_service.dart';
import 'package:digital_notebook/services/store_calendar.dart';

final testInstant = DateTime.utc(2026, 12, 30, 15);

const testEmployees = [
  EmployeeRecord(
    id: 'one',
    name: 'Ana Lima',
    shortName: 'Ana',
    color: '#FFFFFF',
  ),
  EmployeeRecord(
    id: 'two',
    name: 'Bia Costa',
    shortName: 'Bia',
    color: '#DC2626',
  ),
];

const testMethods = [
  PaymentMethodRecord(id: 'card', name: 'Cartão', active: true),
  PaymentMethodRecord(id: 'cash', name: 'Dinheiro', active: true),
  PaymentMethodRecord(id: 'legacy', name: 'Vale antigo', active: false),
  PaymentMethodRecord(id: 'unused', name: 'Outro vale antigo', active: false),
];

SaleRecord testSale({
  String id = 'sale',
  String employee = 'one',
  String method = 'card',
  String product = 'Bolsa',
  int grossAmount = 4990,
  DateTime? soldAt,
  bool pending = false,
  String? notes,
}) => SaleRecord(
  id: id,
  employeeId: employee,
  paymentMethodId: method,
  productName: product,
  quantity: 2,
  grossAmount: grossAmount,
  soldAt: soldAt ?? testInstant,
  hasPendingWrites: pending,
  notes: notes,
);

SalesRecordsService testService({
  List<SaleRecord> sales = const [],
  Stream<RecordsSnapshot<SaleRecord>> Function(DateTime, DateTime)? watchSales,
}) => SalesRecordsService(
  calendar: StoreCalendar(now: () => testInstant),
  watchSales:
      watchSales ??
      (start, end) {
        return Stream.value(
          RecordsSnapshot(
            sales
                .where(
                  (sale) =>
                      !sale.soldAt.isBefore(start) && sale.soldAt.isBefore(end),
                )
                .toList(),
            isFromCache: false,
          ),
        );
      },
  watchEmployees: () =>
      Stream.value(const RecordsSnapshot(testEmployees, isFromCache: false)),
  watchPaymentMethods: () =>
      Stream.value(const RecordsSnapshot(testMethods, isFromCache: false)),
);

class TestColumnOrderPreferences implements ColumnOrderPreferences {
  TestColumnOrderPreferences([this.saved = const []]);

  List<String> saved;
  int writes = 0;

  @override
  Future<List<String>> read() async => saved;

  @override
  Future<void> save(List<String> ids) async {
    saved = [...ids];
    writes++;
  }
}
