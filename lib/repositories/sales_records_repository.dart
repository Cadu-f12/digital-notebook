import 'dart:async';
import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/employee_record.dart';
import '../models/payment_method_record.dart';
import '../models/records_access_denied_exception.dart';
import '../models/records_snapshot.dart';
import '../models/sale_draft.dart';
import '../models/sale_record.dart';
import '../models/sale_write_stage.dart';

abstract interface class SaleWriter {
  String allocateId();
  Future<SaleRecord?> findSale(String id);
  Stream<SaleWriteStage> createSale(
    NewSaleIdentity identity,
    String employeeId,
    SaleDraft draft,
  );
  Stream<SaleWriteStage> updateSale(
    SaleRecord original,
    SaleDraft draft, {
    DateTime? correctedSoldAt,
  });
  Stream<SaleWriteStage> deleteSale(String id);
}

class SaleRepository implements SaleWriter {
  SaleRepository(this._firestore);

  static const collectionName = 'sales';
  final FirebaseFirestore _firestore;

  Stream<RecordsSnapshot<SaleRecord>> watchSoldBetween(
    DateTime start,
    DateTime end,
  ) {
    return _firestore
        .collection(collectionName)
        .where('soldAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('soldAt', isLessThan: Timestamp.fromDate(end))
        .orderBy('soldAt')
        .watchRecords(collectionName, _readSale);
  }

  Stream<bool> watchEmployeeHistory(String employeeId) => _firestore
      .collection(collectionName)
      .where(
        'employeeRef',
        isEqualTo: _firestore
            .collection(EmployeeRepository.collectionName)
            .doc(employeeId),
      )
      .limit(1)
      .watchRecords(collectionName, (document) => document.id)
      .map((snapshot) => snapshot.records.isNotEmpty);

  @override
  String allocateId() => _firestore.collection(collectionName).doc().id;

  @override
  Future<SaleRecord?> findSale(String id) async {
    try {
      final document = await _firestore
          .collection(collectionName)
          .doc(id)
          .get();
      return document.exists ? _readSale(document) : null;
    } on FirebaseException catch (error) {
      throw _writeException(error);
    }
  }

  @override
  Stream<SaleWriteStage> createSale(
    NewSaleIdentity identity,
    String employeeId,
    SaleDraft draft,
  ) {
    final reference = _firestore.collection(collectionName).doc(identity.id);
    final fields = <String, Object?>{
      'employeeRef': _firestore
          .collection(EmployeeRepository.collectionName)
          .doc(employeeId),
      'paymentMethodRef': _paymentReference(draft.paymentMethodId),
      'productName': draft.productName,
      'quantity': draft.quantity,
      'grossAmount': draft.grossAmount,
      'soldAt': Timestamp.fromDate(identity.soldAt),
      if (draft.notes != null) 'notes': draft.notes,
    };
    return _watchWrite(
      reference,
      () => reference.set({
        ...fields,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      localFields: fields,
    );
  }

  @override
  Stream<SaleWriteStage> updateSale(
    SaleRecord original,
    SaleDraft draft, {
    DateTime? correctedSoldAt,
  }) {
    final reference = _firestore.collection(collectionName).doc(original.id);
    final changes = <String, Object?>{
      if (draft.productName != original.productName)
        'productName': draft.productName,
      if (draft.quantity != original.quantity) 'quantity': draft.quantity,
      if (draft.grossAmount != original.grossAmount)
        'grossAmount': draft.grossAmount,
      if (draft.paymentMethodId != original.paymentMethodId)
        'paymentMethodRef': _paymentReference(draft.paymentMethodId),
      if (draft.notes != original.notes) 'notes': draft.notes,
      if (correctedSoldAt != null)
        'soldAt': _correctedTimestamp(
          correctedSoldAt,
          original.soldAtSubMicrosecond,
        ),
    };
    return _watchWrite(
      reference,
      () => reference.update({
        for (final entry in changes.entries)
          entry.key: entry.value ?? FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      localFields: changes,
    );
  }

  @override
  Stream<SaleWriteStage> deleteSale(String id) {
    final reference = _firestore.collection(collectionName).doc(id);
    return _watchWrite(reference, reference.delete, deleting: true);
  }

  DocumentReference<Map<String, dynamic>> _paymentReference(String id) =>
      _firestore.collection(PaymentMethodRepository.collectionName).doc(id);

  Timestamp _correctedTimestamp(DateTime instant, int subMicrosecond) {
    final stamp = Timestamp.fromDate(instant);
    return Timestamp(stamp.seconds, stamp.nanoseconds + subMicrosecond);
  }

  Stream<SaleWriteStage> _watchWrite(
    DocumentReference<Map<String, dynamic>> reference,
    Future<void> Function() write, {
    bool deleting = false,
    Map<String, Object?> localFields = const {},
  }) {
    return Stream.multi((events) {
      var settled = false;
      var reportedLocal = false;
      final subscription = reference
          .snapshots(includeMetadataChanges: true)
          .listen(
            (document) {
              if (settled || reportedLocal) return;
              final data = document.data();
              final applied = deleting
                  ? !document.exists && document.metadata.isFromCache
                  : data != null &&
                        document.metadata.hasPendingWrites &&
                        localFields.entries.every(
                          (entry) => data[entry.key] == entry.value,
                        );
              if (applied) {
                reportedLocal = true;
                events.add(SaleWriteStage.local);
              }
            },
            onError: (Object _) {
              // The write future is the authoritative result of this request.
            },
          );
      events.onCancel = () {
        settled = true;
        return subscription.cancel();
      };

      unawaited(() async {
        try {
          await write();
          if (!settled) events.add(SaleWriteStage.confirmed);
        } catch (error, stackTrace) {
          if (!settled) events.addError(_writeException(error), stackTrace);
        } finally {
          if (!settled) {
            settled = true;
            events.close();
          }
        }
      }());
    });
  }

  SaleWriteException _writeException(Object error) => SaleWriteException(
    accessDenied:
        error is FirebaseException &&
        (error.code == 'permission-denied' || error.code == 'unauthenticated'),
  );

  SaleRecord _readSale(DocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data()!;
    final soldAt = _field<Timestamp>(data, 'soldAt');
    return SaleRecord(
      id: document.id,
      employeeId: _referenceId(
        data,
        'employeeRef',
        EmployeeRepository.collectionName,
      ),
      paymentMethodId: _referenceId(
        data,
        'paymentMethodRef',
        PaymentMethodRepository.collectionName,
      ),
      productName: _field<String>(data, 'productName'),
      quantity: _positiveInteger(data, 'quantity'),
      grossAmount: _positiveInteger(data, 'grossAmount'),
      soldAt: soldAt.toDate(),
      soldAtSubMicrosecond: soldAt.nanoseconds % 1000,
      createdAt: _optionalField<Timestamp>(data, 'createdAt')?.toDate(),
      updatedAt: _optionalField<Timestamp>(data, 'updatedAt')?.toDate(),
      hasPendingWrites: document.metadata.hasPendingWrites,
      notes: _optionalField<String>(data, 'notes'),
    );
  }

  String _referenceId(
    Map<String, dynamic> data,
    String field,
    String collection,
  ) {
    final reference = _field<DocumentReference<Object?>>(data, field);
    final segments = reference.path.split('/');
    if (segments.length == 2 && segments.first == collection) {
      return reference.id;
    }
    throw FormatException('$field must reference a document in $collection.');
  }
}

class EmployeeRepository {
  EmployeeRepository(this._firestore);

  static const collectionName = 'employees';
  final FirebaseFirestore _firestore;

  Stream<RecordsSnapshot<EmployeeRecord>> watchAll() {
    return _firestore.collection(collectionName).watchRecords(collectionName, (
      document,
    ) {
      final data = document.data();
      return EmployeeRecord(
        id: document.id,
        name: _field<String>(data, 'name'),
        shortName: _field<String>(data, 'shortName'),
        color: _field<String>(data, 'color'),
        active: data['active'] == true,
      );
    });
  }
}

class PaymentMethodRepository {
  PaymentMethodRepository(this._firestore);

  static const collectionName = 'payment_methods';
  final FirebaseFirestore _firestore;

  Stream<RecordsSnapshot<PaymentMethodRecord>> watchAll() {
    return _firestore.collection(collectionName).watchRecords(collectionName, (
      document,
    ) {
      final data = document.data();
      final feeRate = _readRate(data['operationFeeRate']);
      return PaymentMethodRecord(
        id: document.id,
        name: _field<String>(data, 'name'),
        active: data['active'] == true,
        commissionRate: _readRate(data['commissionRate']),
        operationFeeRate: feeRate,
        invalidOperationFeeRate:
            data['operationFeeRate'] != null && feeRate == null,
      );
    });
  }
}

int? _readRate(Object? value) =>
    value is int && value >= 0 && value <= 10000 ? value : null;

T _field<T>(Map<String, dynamic> data, String field) {
  final value = data[field];
  if (value is T) return value;
  throw FormatException('$field must be $T (found ${value.runtimeType}).');
}

T? _optionalField<T>(Map<String, dynamic> data, String field) =>
    data[field] == null ? null : _field<T>(data, field);

int _positiveInteger(Map<String, dynamic> data, String field) {
  final value = data[field];
  if (value is int && value > 0) return value;
  // Console and import tools can encode integral values as Firestore doubles.
  if (value is double &&
      value.isFinite &&
      value > 0 &&
      value < 9223372036854775808.0 &&
      value == value.truncateToDouble()) {
    return value.toInt();
  }
  throw FormatException(
    '$field must be a positive integer (found ${value.runtimeType}).',
  );
}

extension on Query<Map<String, dynamic>> {
  Stream<RecordsSnapshot<T>> watchRecords<T>(
    String collection,
    T Function(QueryDocumentSnapshot<Map<String, dynamic>>) readDocument,
  ) {
    return snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final records = <T>[];
          var invalidDocuments = 0;
          for (final document in snapshot.docs) {
            try {
              records.add(readDocument(document));
            } on FormatException catch (error) {
              invalidDocuments++;
              developer.log(
                'Skipped ${document.reference.path}: ${error.message}',
                name: 'sales_records.firestore',
              );
            }
          }
          return RecordsSnapshot(
            records,
            isFromCache: snapshot.metadata.isFromCache,
            invalidDocumentCount: invalidDocuments,
          );
        })
        .handleError((Object error, StackTrace stackTrace) {
          final code = error is FirebaseException
              ? error.code
              : error.runtimeType;
          developer.log(
            'Could not read $collection ($code).',
            name: 'sales_records.firestore',
            stackTrace: stackTrace,
          );
          if (code == 'permission-denied' || code == 'unauthenticated') {
            throw const RecordsAccessDeniedException();
          }
          // Throwing the same object preserves the original stream error.
          throw error;
        });
  }
}
