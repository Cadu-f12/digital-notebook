import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/employee_record.dart';
import '../../models/sale_record.dart';
import '../../models/sales_column.dart';
import '../../services/reporting_service.dart';
import '../../services/sale_mutation_service.dart';
import '../cubits/controllers/reporting_cubit.dart';
import '../cubits/controllers/sale_actions_cubit.dart';
import '../cubits/controllers/sales_records_cubit.dart';
import '../cubits/states/reporting_state.dart';
import '../cubits/states/sale_actions_state.dart';
import '../cubits/states/sales_records_states.dart';
import '../widgets/delete_sale_dialog.dart';
import '../widgets/reporting_widgets.dart';
import '../widgets/sale_details_dialog.dart';
import '../widgets/sales_date_dialog.dart';
import '../widgets/sales_records_format.dart';
import '../widgets/sales_records_grid.dart';
import 'reports_screen.dart';
import 'sale_form_screen.dart';

const _headerContentInset = 12.0;
const _headerLeadingSize = 24.0;
const _headerLeadingGap = 10.0;
const _headerSecondaryInk = Color(0xFF4C5660);

class SalesRecordsScreen extends StatefulWidget {
  const SalesRecordsScreen({
    super.key,
    this.verifiedEmployeeId,
    this.onVerifyAuthorization,
    this.reporting,
  });

  final String? verifiedEmployeeId;
  final VoidCallback? onVerifyAuthorization;
  final ReportingService? reporting;

  @override
  State<SalesRecordsScreen> createState() => _SalesRecordsScreenState();
}

class _SalesRecordsScreenState extends State<SalesRecordsScreen> {
  bool _formOpen = false;
  bool _formSaving = false;
  bool _reportsOpen = false;
  late final ReportingCubit? _reports = switch (widget.reporting) {
    final service? => ReportingCubit(service),
    null => null,
  };
  String? _saleId;
  String? _preselectedMethod;
  SaleChange? _recovery;
  EmployeeRecord? _lastGreetingEmployee;

  bool get _canChangeSales => widget.verifiedEmployeeId != null;

  void _showForm({String? saleId, String? methodId, SaleChange? recovery}) {
    if (_formSaving) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _reports?.setVisible(false);
    setState(() {
      _formOpen = true;
      _saleId = saleId;
      _preselectedMethod = methodId;
      _recovery = recovery;
    });
  }

  void _closeForm() {
    if (_formSaving) return;
    setState(() {
      _formOpen = false;
      _recovery = null;
    });
    _reports?.setVisible(_reportsOpen);
  }

  void _selectDestination({required bool reports}) {
    if (_formSaving) return;
    setState(() {
      _reportsOpen = reports;
      _formOpen = false;
      _recovery = null;
    });
    _reports?.setVisible(reports);
  }

  @override
  void dispose() {
    final reporting = _reports;
    if (reporting != null) unawaited(reporting.close());
    super.dispose();
  }

  Future<void> _confirmDeletion(String saleId) async {
    final state = context.read<SalesRecordsCubit>().state;
    if (state is! SalesRecordsReady) return;
    final actions = context.read<SaleActionsCubit>();
    if (actions.isWriting(saleId)) return;
    final entry = _findSale(state, saleId);
    if (entry == null) return;
    final (sale, column) = entry;
    await showDialog<void>(
      context: context,
      builder: (_) => DeleteSaleDialog(
        sale: sale,
        method: column.method,
        employee: state.sales.employees[sale.employeeId],
        onConfirm: () => actions.submit(DeleteSale(sale)),
      ),
    );
  }

  (SaleRecord, SalesColumn)? _findSale(SalesRecordsReady state, String saleId) {
    for (final column in state.columns) {
      for (final sale in column.sales) {
        if (sale.id == saleId) return (sale, column);
      }
    }
    return null;
  }

  void _showNotice(BuildContext context, SaleActionsState state) {
    _reports?.setPendingChanges(state.pendingChanges);
    final notice = state.notice;
    if (notice == null) return;
    final change = notice.change;
    final message = switch (notice) {
      SaleActionNotice(:final problem?) =>
        change is DeleteSale
            ? 'Não foi possível excluir a venda. Tente novamente.'
            : saleProblemMessage(problem),
      SaleActionNotice(queued: true) => switch (change) {
        CreateSale() => 'Venda salva neste aparelho. Aguardando sincronização.',
        EditSale() =>
          'Alteração salva neste aparelho. Aguardando sincronização.',
        DeleteSale() => 'Exclusão aguardando sincronização.',
      },
      _ => change is DeleteSale ? 'Venda excluída.' : 'Venda sincronizada.',
    };
    final canRecover =
        notice.problem != null && change is! DeleteSale && !_formOpen;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        action: canRecover
            ? SnackBarAction(
                label: 'Revisar',
                onPressed: () {
                  if (_reports?.state.calculation != null) {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                  _showForm(recovery: change);
                },
              )
            : null,
      ),
    );
  }

  Future<void> _selectDate(BuildContext context, DateTime day) async {
    final cubit = context.read<SalesRecordsCubit>();
    final selected = await showDialog<DateTime>(
      context: context,
      builder: (_) => SalesDateDialog(selectedDay: day, today: cubit.today),
    );
    if (selected != null && context.mounted) await cubit.selectDay(selected);
  }

  void _openDetails(BuildContext context, String saleId) {
    final cubit = context.read<SalesRecordsCubit>();
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return BlocProvider.value(
          value: cubit,
          child: BlocBuilder<SalesRecordsCubit, SalesRecordsState>(
            builder: (context, state) {
              if (state is SalesRecordsReady) {
                for (final column in state.columns) {
                  for (final sale in column.sales) {
                    if (sale.id == saleId) {
                      return SaleDetailsDialog(
                        sale: sale,
                        employee: state.sales.employees[sale.employeeId],
                        method: column.method,
                        day: cubit.dayAt(sale.soldAt),
                      );
                    }
                  }
                }
              }
              return AlertDialog(
                title: const Text('Detalhes da venda'),
                content: const Text('Esta venda está indisponível.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Fechar'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final reporting = _reports;
    final page = BlocConsumer<SalesRecordsCubit, SalesRecordsState>(
      listener: (_, state) {
        if (state is SalesRecordsFailed && state.accessDenied) {
          _lastGreetingEmployee = null;
        } else if (state is SalesRecordsReady) {
          final employee = state.sales.employees[widget.verifiedEmployeeId];
          if (employee != null || !state.sales.isFromCache) {
            _lastGreetingEmployee = employee;
          }
        }
      },
      builder: (context, state) {
        final cubit = context.read<SalesRecordsCubit>();
        final ready = state is SalesRecordsReady ? state : null;
        final employee = ready?.sales.employees[widget.verifiedEmployeeId];
        final greetingEmployee =
            employee ??
            (_lastGreetingEmployee?.id == widget.verifiedEmployeeId
                ? _lastGreetingEmployee
                : null);
        final methods = ready?.sales.paymentMethods ?? const [];
        return Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            bottom: false,
            child: _formOpen
                ? SaleFormScreen(
                    key: ValueKey((_saleId, _preselectedMethod, _recovery)),
                    actions: context.read<SaleActionsCubit>(),
                    employee: employee,
                    employees: ready?.sales.employees ?? const {},
                    methods: methods,
                    today: cubit.today,
                    dayAt: cubit.dayAt,
                    onVerify: widget.onVerifyAuthorization ?? () {},
                    onClose: _closeForm,
                    onSavingChanged: (saving) =>
                        setState(() => _formSaving = saving),
                    onSaved: (day) {
                      _closeForm();
                      cubit.selectDay(day);
                    },
                    preselectedMethod: _preselectedMethod,
                    saleId: _saleId,
                    recovery: _recovery,
                  )
                : _reportsOpen && reporting != null
                ? PopScope(
                    canPop: false,
                    onPopInvokedWithResult: (didPop, _) {
                      if (!didPop) _selectDestination(reports: false);
                    },
                    child: BlocProvider.value(
                      value: reporting,
                      child: const ReportingTheme(child: ReportsScreen()),
                    ),
                  )
                : _buildLedgerPage(context, cubit, state, greetingEmployee),
          ),
          bottomNavigationBar: _RecordsNavigation(
            adding: _formOpen && _saleId == null && _recovery is! EditSale,
            reporting: _reportsOpen && !_formOpen,
            onRecords: (_formOpen || _reportsOpen) && !_formSaving
                ? () => _selectDestination(reports: false)
                : null,
            onReports:
                reporting != null &&
                    !_formSaving &&
                    (!_reportsOpen || _formOpen)
                ? () => _selectDestination(reports: true)
                : null,
            onAdd:
                _canChangeSales &&
                    ready != null &&
                    !_formSaving &&
                    (!_formOpen || _saleId != null || _recovery is EditSale)
                ? () => _showForm()
                : null,
          ),
        );
      },
    );
    if (!_canChangeSales) return page;
    return MultiBlocListener(
      listeners: [
        BlocListener<SaleActionsCubit, SaleActionsState>(listener: _showNotice),
        if (reporting != null)
          BlocListener<ReportingCubit, ReportingState>(
            bloc: reporting,
            listenWhen: (previous, current) =>
                previous.status != current.status &&
                current.status == ReportingStatus.accessDenied,
            listener: (_, _) => widget.onVerifyAuthorization?.call(),
          ),
        BlocListener<SalesRecordsCubit, SalesRecordsState>(
          listenWhen: (_, state) =>
              state is SalesRecordsFailed && state.accessDenied,
          listener: (_, _) => widget.onVerifyAuthorization?.call(),
        ),
      ],
      child: page,
    );
  }

  Widget _buildLedgerPage(
    BuildContext context,
    SalesRecordsCubit cubit,
    SalesRecordsState state,
    EmployeeRecord? greetingEmployee,
  ) {
    final accessDenied = state is SalesRecordsFailed && state.accessDenied;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: constraints.maxHeight * 0.75,
            ),
            child: SingleChildScrollView(
              key: const ValueKey('sales-records-header'),
              primary: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_canChangeSales)
                    BlocSelector<SaleActionsCubit, SaleActionsState, int>(
                      selector: (state) => state.pendingDeletes,
                      builder: (context, count) => count == 0
                          ? const SizedBox.shrink()
                          : const _RecordsBanner(
                              'Há exclusões aguardando sincronização.',
                            ),
                    ),
                  if (_canChangeSales)
                    BlocSelector<
                      SaleActionsCubit,
                      SaleActionsState,
                      SaleChange?
                    >(
                      selector: (state) => state.recoverable.firstOrNull,
                      builder: (context, recovery) => recovery == null
                          ? const SizedBox.shrink()
                          : _RecordsBanner(
                              'Há uma alteração rejeitada pelo Firestore.',
                              retryLabel: 'Revisar venda',
                              onRetry: () => _showForm(recovery: recovery),
                            ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _DateButton(
                          day: state.day,
                          onTap: () => _selectDate(context, state.day),
                        ),
                        if (_canChangeSales && !accessDenied) ...[
                          const SizedBox(height: 8),
                          _EmployeeGreeting(employee: greetingEmployee),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: switch (state) {
              SalesRecordsLoading() => const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Carregando registros',
                ),
              ),
              SalesRecordsFailed(:final accessDenied) => _RecordsMessage(
                text: accessDenied
                    ? 'Você não tem acesso aos registros.'
                    : 'Não foi possível carregar os registros.',
                onRetry: cubit.retry,
              ),
              final SalesRecordsReady ready => _buildRecords(
                context,
                cubit,
                ready,
              ),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRecords(
    BuildContext context,
    SalesRecordsCubit cubit,
    SalesRecordsReady state,
  ) {
    final hasSales = state.columns.any((column) => column.sales.isNotEmpty);
    final hasInvalidDocuments = state.sales.invalidDocumentCount > 0;
    final cacheMessage = state.sales.isFromCache
        ? state.sales.salesAreFromCache && !hasSales
              ? 'Sem dados confirmados para esta data neste aparelho.'
              : 'Exibindo dados disponíveis neste aparelho.'
        : null;
    if (state.columns.isEmpty) {
      return _RecordsMessage(
        text: hasInvalidDocuments
            ? 'Alguns registros não puderam ser lidos.'
            : cacheMessage ?? 'Nenhuma venda registrada nesta data.',
        onRetry: state.sales.isFromCache || hasInvalidDocuments
            ? cubit.retry
            : null,
      );
    }
    Widget buildGrid(Set<String> confirmedSaleIds) => SalesRecordsGrid(
      key: ValueKey(state.day),
      columns: state.columns,
      employees: state.sales.employees,
      confirmedSaleIds: confirmedSaleIds,
      onReorder: cubit.reorderColumns,
      onDetails: (saleId) => _openDetails(context, saleId),
      onAdd: _canChangeSales ? (id) => _showForm(methodId: id) : null,
      onEdit: _canChangeSales ? (id) => _showForm(saleId: id) : null,
      onDelete: _canChangeSales ? _confirmDeletion : null,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cacheMessage != null)
          _RecordsBanner(cacheMessage)
        else if (!hasSales && !hasInvalidDocuments)
          const _RecordsBanner('Nenhuma venda registrada nesta data.'),
        if (hasInvalidDocuments)
          const _RecordsBanner('Alguns registros não puderam ser lidos.'),
        if (state.columnOrderSaveFailed)
          _RecordsBanner(
            'Não foi possível salvar a ordem das colunas.',
            onRetry: cubit.retryOrderSave,
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: _canChangeSales
                ? BlocSelector<SaleActionsCubit, SaleActionsState, Set<String>>(
                    selector: (state) => state.confirmedSaleIds,
                    builder: (_, confirmed) => buildGrid(confirmed),
                  )
                : buildGrid(const {}),
          ),
        ),
      ],
    );
  }
}

class _EmployeeGreeting extends StatelessWidget {
  const _EmployeeGreeting({required this.employee});

  final EmployeeRecord? employee;

  @override
  Widget build(BuildContext context) {
    final name = employee?.name.trim();
    const fontSize = 14.0;
    const lineHeight = 1.4;
    const style = TextStyle(
      color: _headerSecondaryInk,
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      height: lineHeight,
    );
    final firstLineHeight =
        MediaQuery.textScalerOf(context).scale(fontSize) * lineHeight;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _headerContentInset),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: SizedBox(
              width: _headerLeadingSize,
              height: firstLineHeight,
              child: const Center(
                child: Icon(Icons.person_outline, size: 18, color: recordsBlue),
              ),
            ),
          ),
          const SizedBox(width: _headerLeadingGap),
          Expanded(
            child: name == null || name.isEmpty
                ? const Text('Olá!', style: style)
                : Text.rich(
                    TextSpan(
                      text: 'Olá, ',
                      children: [
                        TextSpan(
                          text: name,
                          style: TextStyle(
                            color: employeeAccent(employee?.color),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    style: style,
                  ),
          ),
        ],
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({required this.day, required this.onTap});

  final DateTime day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: recordsBlueSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: recordsBlue),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _headerContentInset,
              vertical: 14,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  size: _headerLeadingSize,
                  color: recordsBlue,
                ),
                const SizedBox(width: _headerLeadingGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatSalesDay(day),
                        style: const TextStyle(
                          color: recordsInk,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Alterar data',
                        style: TextStyle(color: _headerSecondaryInk),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down, color: recordsBlue),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecordsMessage extends StatelessWidget {
  const _RecordsMessage({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                child: const Text('Tentar novamente'),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecordsBanner extends StatelessWidget {
  const _RecordsBanner(
    this.message, {
    this.onRetry,
    this.retryLabel = 'Tentar novamente',
  });

  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF2F5F7),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              message,
              style: const TextStyle(color: recordsInk, fontSize: 12),
            ),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: Text(retryLabel)),
          ],
        ),
      ),
    );
  }
}

class _RecordsNavigation extends StatelessWidget {
  const _RecordsNavigation({
    required this.adding,
    required this.reporting,
    this.onRecords,
    this.onAdd,
    this.onReports,
  });

  final bool adding;
  final bool reporting;
  final VoidCallback? onRecords;
  final VoidCallback? onAdd;
  final VoidCallback? onReports;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFDBDFE3))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 5, 4, 5),
          child: Row(
            children: [
              Expanded(
                child: _NavigationItem(
                  icon: Icons.edit_note,
                  label: 'Registros',
                  selected: !adding && !reporting,
                  onTap: onRecords,
                ),
              ),
              Expanded(
                child: _NavigationItem(
                  icon: Icons.add,
                  label: 'Adicionar',
                  primary: true,
                  selected: adding,
                  onTap: onAdd,
                ),
              ),
              Expanded(
                child: _NavigationItem(
                  icon: Icons.bar_chart,
                  label: 'Relatórios',
                  selected: reporting,
                  onTap: onReports,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.icon,
    required this.label,
    this.selected = false,
    this.primary = false,
    this.onTap,
  });

  final VoidCallback? onTap;
  final IconData icon;
  final String label;
  final bool selected;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: selected || onTap != null,
      onTap: onTap,
      selected: selected,
      label: label,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected && !primary ? recordsBlueSurface : Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (primary)
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: recordsBlue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: Colors.white, size: 26),
                    )
                  else
                    Icon(
                      icon,
                      color: selected ? recordsBlue : const Color(0xFF5F6973),
                    ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected ? recordsBlue : const Color(0xFF5F6973),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
