import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digital_notebook/models/employee_record.dart';
import 'package:digital_notebook/models/payment_method_record.dart';
import 'package:digital_notebook/models/sale_draft.dart';
import 'package:digital_notebook/models/sale_record.dart';
import 'package:digital_notebook/models/sale_write_stage.dart';
import 'package:digital_notebook/repositories/sales_records_repository.dart';
import 'package:digital_notebook/services/sale_mutation_service.dart';
import 'package:digital_notebook/services/store_calendar.dart';
import 'package:digital_notebook/views/cubits/controllers/sale_actions_cubit.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

const seller = EmployeeRecord(
  id: 'seller-a',
  name: 'Ana',
  shortName: 'Ana',
  color: '#006600',
  active: true,
);
const cash = PaymentMethodRecord(id: 'cash', name: 'Dinheiro', active: true);
const card = PaymentMethodRecord(id: 'card', name: 'Cartão', active: false);
const draft = SaleDraft(
  productName: 'Bermuda',
  quantity: 1,
  grossAmount: 5000,
  paymentMethodId: 'cash',
);

void main() {
  test('BRL input is converted exactly to positive integer cents', () {
    expect(parseSaleAmount('50,00'), 5000);
    expect(parseSaleAmount('1.234,56'), 123456);
    expect(parseSaleAmount('0,01'), 1);
    expect(parseSaleAmount('14'), 1400);
    for (final invalid in ['', '0,00', '-50', '1,001', '1.25', r'R$1']) {
      expect(parseSaleAmount(invalid), isNull, reason: invalid);
    }
  });

  test(
    'Create writes document references, cents and both server timestamps',
    () async {
      final firestore = FakeFirebaseFirestore();
      final store = StoreCalendar(now: () => DateTime.utc(2026, 12, 31, 2, 50));
      final service = SaleMutationService(SaleRepository(firestore), store);
      final identity = service.allocateSale();
      expect(
        await service
            .submit(
              CreateSale(identity, seller.id, draft),
              employee: seller,
              methods: [cash],
            )
            .last,
        SaleWriteStage.confirmed,
      );

      final data = (await firestore.doc('sales/${identity.id}').get()).data()!;
      expect(data['employeeRef'], firestore.doc('employees/seller-a'));
      expect(data['paymentMethodRef'], firestore.doc('payment_methods/cash'));
      expect(data['grossAmount'], 5000);
      expect(data['grossAmount'], isA<int>());
      expect((data['soldAt'] as Timestamp).toDate().toUtc(), identity.soldAt);
      expect(data['createdAt'], isA<Timestamp>());
      expect(data['updatedAt'], isA<Timestamp>());
      expect(data.containsKey('id'), isFalse);
      expect(data.containsKey('notes'), isFalse);
      expect(store.dayAt(identity.soldAt), DateTime.utc(2026, 12, 30));
    },
  );

  test('An unavailable employee or an inactive method blocks creation', () {
    final service = SaleMutationService(
      SaleRepository(FakeFirebaseFirestore()),
      StoreCalendar(),
    );
    expect(
      () => service.submit(
        CreateSale(service.allocateSale(), seller.id, draft),
        methods: [cash],
      ),
      throwsA(
        isA<SaleValidationException>().having(
          (error) => error.problem,
          'problem',
          SaleProblem.unavailableEmployee,
        ),
      ),
    );
    expect(
      () => service.submit(
        CreateSale(
          service.allocateSale(),
          seller.id,
          const SaleDraft(
            productName: 'Bermuda',
            quantity: 1,
            grossAmount: 5000,
            paymentMethodId: 'card',
          ),
        ),
        employee: seller,
        methods: [card],
      ),
      throwsA(
        isA<SaleValidationException>().having(
          (error) => error.problem,
          'problem',
          SaleProblem.unavailablePayment,
        ),
      ),
    );
  });

  test(
    'Editing retains the original seller, time precision and inactive method',
    () async {
      final firestore = FakeFirebaseFirestore();
      final repository = SaleRepository(firestore);
      final service = SaleMutationService(repository, StoreCalendar());
      final sale = firestore.doc('sales/original');
      final soldAt = DateTime.utc(2026, 12, 30, 12, 24, 51);
      final stamp = Timestamp(Timestamp.fromDate(soldAt).seconds, 123456789);
      final created = Timestamp.fromDate(soldAt);
      await sale.set({
        'employeeRef': firestore.doc('employees/original-seller'),
        'paymentMethodRef': firestore.doc('payment_methods/card'),
        'productName': 'Bolsa',
        'quantity': 2,
        'grossAmount': 3200,
        'notes': 'Original note',
        'soldAt': stamp,
        'createdAt': created,
        'updatedAt': created,
      });
      final original = (await service.findSale(sale.id))!;
      // A concurrent change to an untouched field must survive the partial update.
      await sale.update({'quantity': 5});
      final change = EditSale(
        original,
        SaleDraft(
          productName: 'Bolsa grande',
          quantity: 2,
          grossAmount: 3200,
          paymentMethodId: 'card',
          day: DateTime.utc(2026, 12, 31),
        ),
      );
      expect(
        await service.submit(change, methods: [card]).last,
        SaleWriteStage.confirmed,
      );
      final result = (await sale.get()).data()!;
      expect(result['employeeRef'], firestore.doc('employees/original-seller'));
      expect(result['paymentMethodRef'], firestore.doc('payment_methods/card'));
      expect(result['createdAt'], created);
      expect(result['quantity'], 5);
      expect(result['productName'], 'Bolsa grande');
      expect(result['soldAt'], Timestamp(stamp.seconds + 86400, 123456789));
      expect(result.containsKey('notes'), isFalse);
      expect(
        (await firestore.collection('sales').get()).docs.single.id,
        sale.id,
      );
    },
  );

  test('São Paulo time-zone gaps and overlaps cannot silently change the sale hour', () {
    final store = StoreCalendar();
    expect(
      store.changeSaleDay(
        DateTime.utc(2026, 12, 31, 3, 30),
        DateTime.utc(2018, 11, 4),
      ),
      isNull,
    );
    expect(
      store.changeSaleDay(
        DateTime.utc(2026, 12, 31, 2, 30),
        DateTime.utc(2019, 2, 16),
      ),
      isNull,
    );
  });

  test(
    'Pending writes permit new entries and retain a rejected draft',
    () async {
      final writer = _ControlledSaleWriter();
      final service = SaleMutationService(writer, StoreCalendar());
      final cubit = SaleActionsCubit(service);
      addTearDown(cubit.close);
      final change = CreateSale(service.allocateSale(), seller.id, draft);
      final submission = cubit.submit(
        change,
        employee: seller,
        methods: [cash],
      );
      final duplicate = await cubit.submit(
        change,
        employee: seller,
        methods: [cash],
      );
      expect(duplicate, SaleProblem.alreadyInProgress);

      writer.events.add(SaleWriteStage.local);
      expect(await submission, isNull);
      expect(cubit.state.notice?.queued, isTrue);
      expect(cubit.isWriting(change.id), isTrue);

      final failed = cubit.stream.firstWhere(
        (state) => state.notice?.problem != null,
      );
      writer.events.addError(const SaleWriteException());
      final state = await failed;
      expect(state.notice?.problem, SaleProblem.rejected);
      expect(state.recoverable.single, same(change));
      expect(cubit.isWriting(change.id), isFalse);
      await writer.events.close();
    },
  );
}

class _ControlledSaleWriter implements SaleWriter {
  final events = StreamController<SaleWriteStage>();

  @override
  String allocateId() => 'stable-id';

  @override
  Stream<SaleWriteStage> createSale(
    NewSaleIdentity identity,
    String employeeId,
    SaleDraft draft,
  ) => events.stream;

  @override
  Future<SaleRecord?> findSale(String id) async => null;

  @override
  Stream<SaleWriteStage> updateSale(
    SaleRecord original,
    SaleDraft draft, {
    DateTime? correctedSoldAt,
  }) => throw UnimplementedError();

  @override
  Stream<SaleWriteStage> deleteSale(String id) => throw UnimplementedError();
}
