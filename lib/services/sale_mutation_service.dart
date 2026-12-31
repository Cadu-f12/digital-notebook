import '../models/employee_record.dart';
import '../models/payment_method_record.dart';
import '../models/sale_draft.dart';
import '../models/sale_record.dart';
import '../models/sale_write_stage.dart';
import '../repositories/sales_records_repository.dart';
import 'store_calendar.dart';

enum SaleProblem {
  invalidFields,
  unavailableEmployee,
  unavailablePayment,
  invalidDate,
  rejected,
  accessDenied,
  alreadyInProgress,
}

final class SaleValidationException implements Exception {
  const SaleValidationException(this.problem);

  final SaleProblem problem;
}

sealed class SaleChange {
  const SaleChange();
  String get id;
}

final class CreateSale extends SaleChange {
  const CreateSale(this.identity, this.employeeId, this.draft);
  final NewSaleIdentity identity;
  final String employeeId;
  final SaleDraft draft;

  @override
  String get id => identity.id;
}

final class EditSale extends SaleChange {
  const EditSale(this.original, this.draft);
  final SaleRecord original;
  final SaleDraft draft;

  @override
  String get id => original.id;
}

final class DeleteSale extends SaleChange {
  const DeleteSale(this.original);
  final SaleRecord original;

  @override
  String get id => original.id;
}

class SaleMutationService {
  SaleMutationService(this._repository, this.calendar);

  final SaleWriter _repository;
  final StoreCalendar calendar;

  NewSaleIdentity allocateSale() =>
      NewSaleIdentity(_repository.allocateId(), calendar.now());

  Future<SaleRecord?> findSale(String id) => _repository.findSale(id);

  Stream<SaleWriteStage> submit(
    SaleChange change, {
    EmployeeRecord? employee,
    Iterable<PaymentMethodRecord> methods = const [],
  }) {
    switch (change) {
      case CreateSale(:final identity, :final employeeId, :final draft):
        _validate(draft);
        if (employee?.id != employeeId || employee?.active != true) {
          throw const SaleValidationException(SaleProblem.unavailableEmployee);
        }
        _requireActiveMethod(draft, methods);
        return _repository.createSale(identity, employeeId, draft);
      case EditSale(:final original, :final draft):
        _validate(draft);
        if (draft.paymentMethodId != original.paymentMethodId) {
          _requireActiveMethod(draft, methods);
        }
        final selected = draft.day;
        DateTime? corrected;
        if (selected != null && selected != calendar.dayAt(original.soldAt)) {
          corrected = calendar.changeSaleDay(original.soldAt, selected);
          if (corrected == null) {
            throw const SaleValidationException(SaleProblem.invalidDate);
          }
        }
        return _repository.updateSale(
          original,
          draft,
          correctedSoldAt: corrected,
        );
      case DeleteSale():
        return _repository.deleteSale(change.id);
    }
  }

  void _validate(SaleDraft draft) {
    if (draft.productName.trim().isEmpty ||
        draft.quantity < 1 ||
        draft.grossAmount < 1 ||
        draft.paymentMethodId.isEmpty) {
      throw const SaleValidationException(SaleProblem.invalidFields);
    }
  }

  void _requireActiveMethod(
    SaleDraft draft,
    Iterable<PaymentMethodRecord> methods,
  ) {
    if (!methods.any(
      (method) => method.id == draft.paymentMethodId && method.active,
    )) {
      throw const SaleValidationException(SaleProblem.unavailablePayment);
    }
  }
}

int? parseSaleAmount(String input) {
  final value = input.trim();
  final match = RegExp(r'^(\d+|\d{1,3}(?:\.\d{3})+)(?:,(\d{1,2}))?$')
      .firstMatch(value);
  if (match == null) return null;
  final whole = BigInt.parse(match[1]!.replaceAll('.', ''));
  final fraction = int.parse((match[2] ?? '').padRight(2, '0'));
  final cents = whole * BigInt.from(100) + BigInt.from(fraction);
  if (cents <= BigInt.zero || cents > BigInt.from(9223372036854775807)) {
    return null;
  }
  return cents.toInt();
}
