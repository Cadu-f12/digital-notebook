import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reporting.dart';
import '../cubits/controllers/reporting_cubit.dart';
import '../cubits/states/reporting_state.dart';
import '../widgets/report_period_dialog.dart';
import '../widgets/reporting_widgets.dart';
import '../widgets/sales_records_format.dart';
import 'commission_screen.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  Future<void> _openCalculation(
    BuildContext context,
    ReportingCubit cubit,
  ) async {
    cubit.openCalculation();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: const ReportingTheme(child: CommissionScreen()),
        ),
      ),
    );
    cubit.closeCalculation();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ReportingCubit>();
    return BlocBuilder<ReportingCubit, ReportingState>(
      builder: (context, state) => ListView(
        key: const PageStorageKey('reports-scroll'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Semantics(
            header: true,
            child: Text(
              'Relatórios',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: recordsBlue, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 12),
          if (state.status != ReportingStatus.accessDenied) ...[
            _PeriodControls(state: state, cubit: cubit),
            const SizedBox(height: 12),
            ReportEmployeeSelector(
              employees: state.employees,
              selected: state.employeeId,
              onChanged: cubit.selectEmployee,
              allowAll: true,
              surface: recordsNeutralSurface,
            ),
            const SizedBox(height: 12),
          ],
          if (state.report case final report?)
            _ReportResults(
              report: report,
              employee: ReportEmployeeName(
                employee: state.employees
                    .where((employee) => employee.id == state.employeeId)
                    .firstOrNull,
                surface: recordsBlueSurface,
              ),
              allEmployees: state.employeeId == null,
            )
          else
            ReportLoadStatus(status: state.status, onRetry: cubit.retry),
          if (state.status == ReportingStatus.ready &&
              state.report != null) ...[
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => _openCalculation(context, cubit),
              child: const Row(
                children: [
                  Icon(Icons.calculate_outlined),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Calcular comissão e diárias'),
                        Text('Selecione os dias trabalhados'),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PeriodControls extends StatelessWidget {
  const _PeriodControls({required this.state, required this.cubit});

  final ReportingState state;
  final ReportingCubit cubit;

  @override
  Widget build(BuildContext context) {
    final period = state.period;
    final start = period.startOf(state.date);
    final label = switch (period) {
      ReportPeriod.day => formatSalesDate(start),
      ReportPeriod.month => MaterialLocalizations.of(
        context,
      ).formatMonthYear(start),
      ReportPeriod.year => '${start.year}',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final option in ReportPeriod.values)
              ChoiceChip(
                label: Text(reportPeriodLabel(option)),
                selected: option == period,
                checkmarkColor: recordsBlue,
                onSelected: (_) => cubit.selectPeriod(option),
              ),
          ],
        ),
        Row(
          children: [
            IconButton(
              style: IconButton.styleFrom(foregroundColor: recordsSecondaryInk),
              tooltip: '${reportPeriodLabel(period)} anterior',
              onPressed: period.step(start, -1).year < ReportPeriod.firstYear
                  ? null
                  : () => cubit.stepPeriod(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: recordsInk,
                  iconColor: recordsSecondaryInk,
                ),
                onPressed: () async {
                  final chosen = await showReportPeriodDialog(
                    context,
                    period: period,
                    date: state.date,
                    today: cubit.today,
                  );
                  if (context.mounted && chosen != null) {
                    cubit.selectDate(chosen);
                  }
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(child: Text(label, textAlign: TextAlign.center)),
                    const Icon(Icons.keyboard_arrow_down),
                  ],
                ),
              ),
            ),
            IconButton(
              style: IconButton.styleFrom(foregroundColor: recordsSecondaryInk),
              tooltip: 'Próximo ${reportPeriodLabel(period).toLowerCase()}',
              onPressed: period.step(start, 1).year > ReportPeriod.lastYear
                  ? null
                  : () => cubit.stepPeriod(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }
}

class _ReportResults extends StatelessWidget {
  const _ReportResults({
    required this.report,
    required this.employee,
    required this.allEmployees,
  });

  final ReportTotals report;
  final ReportEmployeeName employee;
  final bool allEmployees;

  @override
  Widget build(BuildContext context) {
    if (report.unavailable) {
      return const ReportCard(
        child: Text(
          'Dados de vendas indisponíveis para este período. Conecte-se para atualizar.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportCard(
          outlined: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Total vendido (bruto)'),
              ReportMetric(amount: report.gross, prominent: true),
              if (allEmployees)
                const Text('Todos os funcionários')
              else
                employee,
              if (report.partial)
                const Text(
                  'Parciais',
                  style: TextStyle(
                    color: recordsBlue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),
        if (report.hasIncompleteFees) ...[
          const SizedBox(height: 8),
          const Text(
            'Algumas taxas estão indisponíveis. Os valores líquidos correspondentes estão incompletos.',
          ),
        ],
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 10.0;
            final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final width = constraints.maxWidth >= 320 * scale
                ? (constraints.maxWidth - spacing) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final payment in report.payments)
                  SizedBox(
                    width: width,
                    child: _PaymentCard(payment: payment),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        Semantics(
          header: true,
          child: Text(
            'Vendas por funcionário',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        for (final row in report.employees)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    ReportEmployeeName(employee: row.employee),
                    Text(formatBrlCents(row.gross)),
                  ],
                ),
                const SizedBox(height: 5),
                LinearProgressIndicator(
                  value: row.share,
                  minHeight: 8,
                  stopIndicatorRadius: 0,
                  trackGap: 0,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: recordsNeutralSurface,
                  color: employeeAccent(
                    row.employee?.color,
                    surface: recordsNeutralSurface,
                  ),
                  semanticsLabel: 'Participação nas vendas',
                  semanticsValue: '${(row.share * 100).round()}%',
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment});

  final PaymentTotals payment;

  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleMedium;
    final fee = payment.fee;
    return ReportCard(
      surface: recordsNeutralSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(payment.method?.name ?? 'Método indisponível', style: title),
          const SizedBox(height: 8),
          const Text('Valor bruto'),
          ReportMetric(amount: payment.gross, color: recordsInk),
          if (fee != null) ...[
            const Divider(),
            Text(
              'Taxa (${formatBasisPoints(payment.method!.operationFeeRate!)})',
            ),
            Text('− ${formatBrlCents(fee)}'),
            const SizedBox(height: 6),
            const Text('Valor líquido'),
            ReportMetric(amount: payment.net!, color: recordsInk),
          ] else if (payment.hasUnavailableFee) ...[
            const Divider(),
            const Text('Taxa indisponível'),
          ],
        ],
      ),
    );
  }
}
