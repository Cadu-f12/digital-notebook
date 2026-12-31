import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/employee_record.dart';
import '../models/payment_method_record.dart';
import '../models/records_access_denied_exception.dart';
import '../models/records_snapshot.dart';
import '../models/sale_record.dart';

class SaleRepository {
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

  SaleRecord _readSale(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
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
      soldAt: _field<Timestamp>(data, 'soldAt').toDate(),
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
      return PaymentMethodRecord(
        id: document.id,
        name: _field<String>(data, 'name'),
        active: data['active'] == true,
      );
    });
  }
}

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
