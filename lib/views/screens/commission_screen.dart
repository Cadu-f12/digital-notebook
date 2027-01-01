import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/employee_record.dart';
import '../../models/reporting.dart';
import '../cubits/controllers/reporting_cubit.dart';
import '../cubits/states/reporting_state.dart';
import '../widgets/report_period_dialog.dart';
import '../widgets/reporting_widgets.dart';
import '../widgets/sales_month_grid.dart';
import '../widgets/sales_records_format.dart';

class CommissionScreen extends StatelessWidget {
  const CommissionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ReportingCubit>();
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                const BackButton(color: recordsBlue),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Calcular comissão e diárias',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: recordsBlue,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
            Expanded(
              child: BlocBuilder<ReportingCubit, ReportingState>(
                builder: (context, state) {
                  final calculation = state.calculation;
                  if (calculation == null) return const SizedBox.shrink();
                  final employee = state.employees
                      .where(
                        (employee) => employee.id == calculation.employeeId,
                      )
                      .firstOrNull;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                    children: [
                      if (state.status != ReportingStatus.accessDenied) ...[
                        ReportEmployeeSelector(
                          employees: state.employees,
                          selected: calculation.employeeId,
                          onChanged: cubit.selectCommissionEmployee,
                        ),
                        const _SectionTitle('Selecione os dias trabalhados'),
                        _WorkedDaysCalendar(
                          initialMonth: state.date,
                          today: cubit.today,
                          days: calculation.days.map((row) => row.day).toSet(),
                          onToggle: cubit.toggleDay,
                          onClear: cubit.clearDays,
                        ),
                        if (calculation.employeeId == null)
                          const Padding(
                            padding: EdgeInsets.only(top: 12),
                            child: Text(
                              'Selecione um funcionário para calcular os valores.',
                            ),
                          )
                        else ...[
                          const _SectionTitle('Diárias'),
                          _DailyPaySection(
                            calculation: calculation,
                            onChanged: cubit.setDailyPay,
                          ),
                        ],
                      ],
                      if (state.status != ReportingStatus.ready) ...[
                        const SizedBox(height: 12),
                        ReportLoadStatus(
                          status: state.status,
                          onRetry: cubit.retry,
                        ),
                      ],
                      if (calculation.totals case final totals?) ...[
                        const _SectionTitle('Resumo das vendas'),
                        _CommissionSummary(totals: totals, employee: employee),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkedDaysCalendar extends StatefulWidget {
  const _WorkedDaysCalendar({
    required this.initialMonth,
    required this.today,
    required this.days,
    required this.onToggle,
    required this.onClear,
  });

  final DateTime initialMonth;
  final DateTime today;
  final Set<DateTime> days;
  final ValueChanged<DateTime> onToggle;
  final VoidCallback onClear;

  @override
  State<_WorkedDaysCalendar> createState() => _WorkedDaysCalendarState();
}

class _WorkedDaysCalendarState extends State<_WorkedDaysCalendar> {
  late DateTime _month = ReportPeriod.month.startOf(widget.initialMonth);

  void _step(int offset) =>
      setState(() => _month = ReportPeriod.month.step(_month, offset));

  Future<void> _chooseMonth() async {
    final month = await showReportPeriodDialog(
      context,
      period: ReportPeriod.month,
      date: _month,
      today: widget.today,
    );
    if (mounted && month != null) setState(() => _month = month);
  }

  @override
  Widget build(BuildContext context) {
    final dayCount = widget.days.length;
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Mês anterior',
              color: recordsBlue,
              onPressed:
                  ReportPeriod.month.step(_month, -1).year <
                      ReportPeriod.firstYear
                  ? null
                  : () => _step(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: _chooseMonth,
                child: Text(
                  MaterialLocalizations.of(context).formatMonthYear(_month),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Próximo mês',
              color: recordsBlue,
              onPressed:
                  ReportPeriod.month.step(_month, 1).year >
                      ReportPeriod.lastYear
                  ? null
                  : () => _step(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        SalesMonthGrid(
          month: _month,
          today: widget.today,
          selectedDays: widget.days,
          onDayPressed: widget.onToggle,
        ),
        const SizedBox(height: 6),
        ReportCard(
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$dayCount',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: recordsBlue,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      Text(
                        dayCount == 1 ? 'Dia selecionado' : 'Dias selecionados',
                      ),
                    ],
                  ),
                ),
              ),
              TextButton(
                onPressed: dayCount == 0 ? null : widget.onClear,
                child: const Text('Limpar'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DailyPaySection extends StatelessWidget {
  const _DailyPaySection({required this.calculation, required this.onChanged});

  final CommissionState calculation;
  final void Function(DateTime, String) onChanged;

  @override
  Widget build(BuildContext context) => ReportCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in calculation.days) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _DailyPayRow(
              key: ValueKey((calculation.employeeId, row.day)),
              row: row,
              onChanged: (input) => onChanged(row.day, input),
            ),
          ),
          const Divider(),
        ],
        _AmountLine(label: 'Total das diárias', amount: calculation.dailyPay),
      ],
    ),
  );
}

class _DailyPayRow extends StatelessWidget {
  const _DailyPayRow({super.key, required this.row, required this.onChanged});

  final DailyPay row;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final date = formatSalesDate(row.day);
    final field = TextFormField(
      initialValue: row.input,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: 'Diária de $date',
        prefixText: 'R\$ ',
        border: const OutlineInputBorder(),
        errorText: row.amount != null
            ? null
            : row.input.trim().isEmpty
            ? 'Informe o valor da diária.'
            : 'Informe um valor válido em reais.',
        errorMaxLines: 3,
      ),
      onChanged: onChanged,
    );
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formatSalesWeekday(row.day),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(date),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth <
              300 * (MediaQuery.textScalerOf(context).scale(16) / 16)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [label, const SizedBox(height: 6), field],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: label),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: field),
              ],
            ),
    );
  }
}

class _CommissionSummary extends StatelessWidget {
  const _CommissionSummary({required this.totals, required this.employee});

  final CommissionTotals totals;
  final EmployeeRecord? employee;

  @override
  Widget build(BuildContext context) {
    if (totals.unavailable) {
      return const ReportCard(
        child: Text(
          'Dados de vendas indisponíveis para os dias selecionados. Conecte-se para atualizar.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (totals.salesPartial) const Text('Parciais'),
              for (final payment in totals.payments) ...[
                _CommissionPayment(payment: payment),
                const Divider(),
              ],
              _AmountLine(label: 'Total vendido', amount: totals.gross),
            ],
          ),
        ),
        const SizedBox(height: 14),
        ReportCard(
          outlined: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                children: [
                  const Text('Total a receber —'),
                  ReportEmployeeName(
                    employee: employee,
                    surface: recordsBlueSurface,
                  ),
                ],
              ),
              if (totals.partial)
                const Text(
                  'Total parcial',
                  style: TextStyle(
                    color: recordsBlue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ReportMetric(amount: totals.payable, prominent: true),
              const SizedBox(height: 6),
              _AmountLine(label: 'Diárias', amount: totals.dailyPay),
              _AmountLine(label: 'Comissões', amount: totals.commission),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommissionPayment extends StatelessWidget {
  const _CommissionPayment({required this.payment});

  final PaymentTotals payment;

  @override
  Widget build(BuildContext context) {
    final rate = payment.method?.commissionRate;
    final commission = payment.commission;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.payments_outlined, size: 20, color: recordsBlue),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                payment.method?.name ?? 'Método indisponível',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (rate != null) Text(formatBasisPoints(rate)),
          ],
        ),
        _AmountLine(label: 'Valor vendido', amount: payment.gross),
        if (commission == null)
          const Text('Comissão indisponível')
        else
          _AmountLine(label: 'Comissão', amount: commission),
      ],
    );
  }
}

class _AmountLine extends StatelessWidget {
  const _AmountLine({required this.label, required this.amount});

  final String label;
  final BigInt amount;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    alignment: WrapAlignment.spaceBetween,
    children: [
      Text(label),
      ReportMetric(amount: amount),
    ],
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Semantics(
      header: true,
      child: Text(label, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}
