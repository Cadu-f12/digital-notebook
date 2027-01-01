import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digital_notebook/repositories/sales_records_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  final soldAt = DateTime.utc(2026, 12, 30, 15, 28);
  final createdAt = soldAt.add(const Duration(seconds: 1));
  final updatedAt = soldAt.add(const Duration(hours: 1));
  final start = DateTime.utc(2026, 12, 30, 3);
  final end = DateTime.utc(2026, 12, 31, 3);

  setUp(() => firestore = FakeFirebaseFirestore());

  Map<String, Object?> saleData() => {
    'employeeRef': firestore.doc('employees/seller'),
    'productName': 'Bolsa',
    'quantity': 2,
    'grossAmount': 4990,
    'paymentMethodRef': firestore.doc('payment_methods/card'),
    'soldAt': Timestamp.fromDate(soldAt),
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
    'notes': 'Separar para retirada.',
  };

  test('Reads the sales schema using the Firestore document ID', () async {
    await firestore.doc('sales/sale-from-console').set(saleData());

    final snapshot = await SaleRepository(firestore)
        .watchSoldBetween(start, end)
        .first;
    final sale = snapshot.records.single;
    expect(snapshot.invalidDocumentCount, 0);
    expect(sale.id, 'sale-from-console');
    expect(sale.employeeId, 'seller');
    expect(sale.paymentMethodId, 'card');
    expect(sale.productName, 'Bolsa');
    expect(sale.quantity, 2);
    expect(sale.grossAmount, 4990);
    expect(sale.soldAt.toUtc(), soldAt);
    expect(sale.createdAt?.toUtc(), createdAt);
    expect(sale.updatedAt?.toUtc(), updatedAt);
    expect(sale.notes, 'Separar para retirada.');
  });

  test(
    'Reads integral doubles and missing optional or unresolved fields',
    () async {
      final data = saleData()
        ..['quantity'] = 2.0
        ..['grossAmount'] = 4990.0
        ..['updatedAt'] = null
        ..remove('createdAt')
        ..remove('notes');
      await firestore.doc('sales/sale').set(data);

      final snapshot = await SaleRepository(firestore)
          .watchSoldBetween(start, end)
          .first;
      final sale = snapshot.records.single;
      expect(snapshot.invalidDocumentCount, 0);
      expect(sale.quantity, 2);
      expect(sale.grossAmount, 4990);
      expect(sale.createdAt, isNull);
      expect(sale.updatedAt, isNull);
      expect(sale.notes, isNull);
    },
  );

  test(
    'One invalid document does not hide valid sales on the same day',
    () async {
      await firestore.doc('sales/valid').set(saleData());
      await firestore
          .doc('sales/fractional-quantity')
          .set(saleData()..['quantity'] = 1.5);
      await firestore
          .doc('sales/wrong-reference')
          .set(saleData()..['paymentMethodRef'] = 'payment_methods/card');
      await firestore
          .doc('sales/next-day')
          .set(saleData()..['soldAt'] = Timestamp.fromDate(end));

      final snapshot = await SaleRepository(firestore)
          .watchSoldBetween(start, end)
          .first;
      expect(snapshot.records.map((sale) => sale.id), ['valid']);
      expect(snapshot.invalidDocumentCount, 2);
    },
  );

  test(
    'Invalid employee or payment method documents preserve valid lookups',
    () async {
      await firestore.doc('employees/seller').set({
        'name': 'Ana Lima',
        'shortName': 'Ana',
        'color': '#DC2626',
        'active': true,
      });
      await firestore.doc('employees/unconfigured').set({
        'name': 'Cadastro incompleto',
      });
      await firestore.doc('payment_methods/card').set({
        'name': 'Cartão',
        'active': true,
      });
      await firestore.doc('payment_methods/unconfigured').set({'name': false});

      final employees = await EmployeeRepository(firestore).watchAll().first;
      final methods = await PaymentMethodRepository(firestore).watchAll().first;

      expect(employees.records.single.id, 'seller');
      expect(employees.invalidDocumentCount, 1);
      expect(methods.records.single.id, 'card');
      expect(methods.invalidDocumentCount, 1);
    },
  );

  test('Reads rates without disabling usable payment methods', () async {
    for (final (id, commission, fee) in <(String, Object?, Object?)>[
      ('card', 125, 400),
      ('cash', 0, null),
      ('malformed', '2%', 1.5),
      ('outside_range', 10001, -1),
    ]) {
      await firestore.doc('payment_methods/$id').set({
        'name': id,
        'active': true,
        'commissionRate': commission,
        'operationFeeRate': fee,
      });
    }
    final snapshot = await PaymentMethodRepository(firestore).watchAll().first;
    final methods = {for (final method in snapshot.records) method.id: method};
    expect(methods['card']?.commissionRate, 125);
    expect(methods['card']?.operationFeeRate, 400);
    expect(methods['cash']?.commissionRate, 0);
    expect(methods['cash']?.invalidOperationFeeRate, isFalse);
    for (final id in ['malformed', 'outside_range']) {
      expect(methods[id]?.commissionRate, isNull);
      expect(methods[id]?.operationFeeRate, isNull);
      expect(methods[id]?.invalidOperationFeeRate, isTrue);
      expect(methods[id]?.active, isTrue);
    }
  });

  test(
    'Finds an inactive employee sale outside the displayed period',
    () async {
      await firestore.doc('sales/historical').set(saleData());
      final repository = SaleRepository(firestore);
      expect(await repository.watchEmployeeHistory('seller').first, isTrue);
      expect(await repository.watchEmployeeHistory('other').first, isFalse);
    },
  );
}
