import '../../../services/sale_mutation_service.dart';

class SaleActionsState {
  const SaleActionsState({
    this.pendingDeletes = 0,
    this.pendingChanges = const [],
    this.recoverable = const [],
    this.confirmedSaleIds = const {},
    this.notice,
  });

  final int pendingDeletes;
  final List<SaleChange> pendingChanges;
  final List<SaleChange> recoverable;
  final Set<String> confirmedSaleIds;
  final SaleActionNotice? notice;
}

class SaleActionNotice {
  const SaleActionNotice(this.change, {this.queued = false, this.problem});

  final SaleChange change;
  final bool queued;
  final SaleProblem? problem;
}
