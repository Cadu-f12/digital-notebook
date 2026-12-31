import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/controllers/sales_records_cubit.dart';
import '../cubits/states/sales_records_states.dart';
import '../widgets/sale_details_dialog.dart';
import '../widgets/sales_date_dialog.dart';
import '../widgets/sales_records_format.dart';
import '../widgets/sales_records_grid.dart';

class SalesRecordsScreen extends StatelessWidget {
  const SalesRecordsScreen({super.key});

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
    return BlocBuilder<SalesRecordsCubit, SalesRecordsState>(
      builder: (context, state) {
        final cubit = context.read<SalesRecordsCubit>();
        return Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: _DateButton(
                    day: state.day,
                    onTap: () => _selectDate(context, state.day),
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
          ),
          bottomNavigationBar: const _RecordsNavigation(),
        );
      },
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
          child: SalesRecordsGrid(
            key: ValueKey(state.day),
            columns: state.columns,
            employees: state.sales.employees,
            onReorder: cubit.reorderColumns,
            onDetails: (saleId) => _openDetails(context, saleId),
          ),
        ),
      ],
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
      color: const Color(0xFFECF0F4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFF9AA4AF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Row(
              children: [
                const Icon(Icons.calendar_month_outlined, color: recordsInk),
                const SizedBox(width: 10),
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
                        style: TextStyle(color: Color(0xFF4C5660)),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down, color: recordsInk),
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
  const _RecordsBanner(this.message, {this.onRetry});

  final String message;
  final VoidCallback? onRetry;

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

class _RecordsNavigation extends StatelessWidget {
  const _RecordsNavigation();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFDBDFE3))),
      ),
      child: const SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(4, 5, 4, 5),
          child: Row(
            children: [
              Expanded(
                child: _NavigationItem(
                  icon: Icons.edit_note,
                  label: 'Registros',
                  selected: true,
                ),
              ),
              Expanded(
                child: _NavigationItem(
                  icon: Icons.add,
                  label: 'Adicionar',
                  primary: true,
                ),
              ),
              Expanded(
                child: _NavigationItem(
                  icon: Icons.bar_chart,
                  label: 'Relatórios',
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
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: selected,
      selected: selected,
      label: label,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEFF6FF) : Colors.white,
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
    );
  }
}
