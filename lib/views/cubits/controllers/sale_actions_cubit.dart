import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../models/employee_record.dart';
import '../../../models/payment_method_record.dart';
import '../../../models/sale_draft.dart';
import '../../../models/sale_record.dart';
import '../../../models/sale_write_stage.dart';
import '../../../services/sale_mutation_service.dart';
import '../states/sale_actions_state.dart';

class SaleActionsCubit extends Cubit<SaleActionsState> {
  SaleActionsCubit(this._service) : super(const SaleActionsState());
  final SaleMutationService _service;
  final _writes = <String, StreamSubscription<SaleWriteStage>>{};
  final _responses = <String, Completer<SaleProblem?>>{};
  final _pendingChanges = <String, SaleChange>{};
  final _recovery = <String, SaleChange>{};
  final _confirmedSaleIds = <String>{};

  bool isWriting(String id) => _writes.containsKey(id);
  NewSaleIdentity allocateSale() => _service.allocateSale();
  Future<SaleRecord?> findSale(String id) => _service.findSale(id);

  Future<SaleProblem?> submit(
    SaleChange change, {
    EmployeeRecord? employee,
    Iterable<PaymentMethodRecord> methods = const [],
  }) {
    if (isClosed) return Future.value(SaleProblem.accessDenied);
    if (isWriting(change.id)) {
      return Future.value(SaleProblem.alreadyInProgress);
    }

    final Stream<SaleWriteStage> updates;
    try {
      updates = _service.submit(change, employee: employee, methods: methods);
    } on SaleValidationException catch (error) {
      return Future.value(error.problem);
    }
    final response = Completer<SaleProblem?>();
    _responses[change.id] = response;

    void complete(SaleProblem? problem) {
      if (!response.isCompleted) response.complete(problem);
      _responses.remove(change.id);
    }

    void fail(Object error) {
      _writes.remove(change.id);
      _pendingChanges.remove(change.id);
      final problem = error is SaleWriteException && error.accessDenied
          ? SaleProblem.accessDenied
          : SaleProblem.rejected;
      final report = response.isCompleted;
      if (report && change is! DeleteSale) _recovery[change.id] = change;
      complete(problem);
      if (report && !isClosed) {
        _emit(SaleActionNotice(change, problem: problem));
      }
    }

    _writes[change.id] = updates.listen(
      (stage) {
        if (isClosed) return;
        _recovery.remove(change.id);
        if (stage == SaleWriteStage.local) {
          _confirmedSaleIds.remove(change.id);
          _pendingChanges[change.id] = change;
          complete(null);
          _emit(SaleActionNotice(change, queued: true));
        } else {
          _pendingChanges.remove(change.id);
          if (change is DeleteSale) {
            _confirmedSaleIds.remove(change.id);
          } else {
            _confirmedSaleIds.add(change.id);
          }
          complete(null);
          _emit(SaleActionNotice(change));
        }
      },
      onError: fail,
      cancelOnError: true,
      onDone: () {
        _writes.remove(change.id);
        if (!response.isCompleted) fail(const SaleWriteException());
      },
    );
    return response.future;
  }

  void _emit(SaleActionNotice notice) => emit(
    SaleActionsState(
      pendingDeletes: _pendingChanges.values.whereType<DeleteSale>().length,
      pendingChanges: List.unmodifiable(_pendingChanges.values),
      recoverable: List.unmodifiable(_recovery.values),
      confirmedSaleIds: Set.unmodifiable(_confirmedSaleIds),
      notice: notice,
    ),
  );

  @override
  Future<void> close() async {
    final subscriptions = _writes.values.toList();
    _writes.clear();
    for (final response in _responses.values) {
      if (!response.isCompleted) response.complete(SaleProblem.accessDenied);
    }
    _responses.clear();
    await super.close();
    await Future.wait(
      subscriptions.map((subscription) => subscription.cancel()),
    );
  }
}
