import 'package:material_ui/material_ui.dart';

import '../../models/employee_record.dart';
import '../cubits/states/reporting_state.dart';
import 'sales_records_format.dart';

class ReportingTheme extends StatelessWidget {
  const ReportingTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: recordsBlue,
          onPrimary: Colors.white,
          primaryContainer: recordsBlueSurface,
          onPrimaryContainer: recordsInk,
          secondaryContainer: recordsBlueSurface,
          onSecondaryContainer: recordsInk,
        ),
        textSelectionTheme: theme.textSelectionTheme.copyWith(
          cursorColor: recordsBlue,
          selectionHandleColor: recordsBlue,
          selectionColor: recordsBlue.withValues(alpha: 0.4),
        ),
      ),
      child: child,
    );
  }
}

class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    this.outlined = false,
    this.surface = recordsBlueSurface,
    required this.child,
  });

  final bool outlined;
  final Color surface;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: surface,
      border: outlined ? Border.all(color: recordsBlue) : null,
      borderRadius: BorderRadius.circular(14),
    ),
    padding: const EdgeInsets.all(14),
    child: child,
  );
}

class ReportEmployeeName extends StatelessWidget {
  const ReportEmployeeName({
    super.key,
    required this.employee,
    this.surface = Colors.white,
  });

  final EmployeeRecord? employee;
  final Color surface;

  @override
  Widget build(BuildContext context) => Text(
    employee?.name ?? 'Funcionário indisponível',
    style: TextStyle(
      color: employeeAccent(employee?.color, surface: surface),
      fontWeight: FontWeight.w700,
    ),
  );
}

class ReportEmployeeSelector extends StatelessWidget {
  const ReportEmployeeSelector({
    super.key,
    required this.employees,
    required this.selected,
    required this.onChanged,
    this.allowAll = false,
    this.surface = recordsBlueSurface,
  });

  final List<EmployeeRecord> employees;
  final String? selected;
  final ValueChanged<String?> onChanged;
  final bool allowAll;
  final Color surface;

  @override
  Widget build(BuildContext context) {
    final known = employees.any((employee) => employee.id == selected);
    return ReportCard(
      surface: surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.person_outline, color: recordsBlue, size: 20),
              SizedBox(width: 8),
              Expanded(child: Text('Funcionário')),
            ],
          ),
          DropdownButton<String>(
            isExpanded: true,
            itemHeight: null,
            value: known
                ? selected
                : allowAll && selected == null
                ? ''
                : null,
            hint: Text(
              selected == null
                  ? 'Selecione um funcionário'
                  : 'Funcionário indisponível',
            ),
            icon: const Icon(Icons.keyboard_arrow_down, color: recordsBlue),
            items: [
              if (allowAll)
                const DropdownMenuItem(
                  value: '',
                  child: Text('Todos os funcionários'),
                ),
              for (final employee in employees)
                DropdownMenuItem(
                  value: employee.id,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: ReportEmployeeName(
                      employee: employee,
                      surface: surface,
                    ),
                  ),
                ),
            ],
            onChanged: (value) => onChanged(value == '' ? null : value),
          ),
        ],
      ),
    );
  }
}

class ReportLoadStatus extends StatelessWidget {
  const ReportLoadStatus({
    super.key,
    required this.status,
    required this.onRetry,
  });

  final ReportingStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => switch (status) {
    ReportingStatus.loading => const LinearProgressIndicator(
      semanticsLabel: 'Carregando dados de vendas',
    ),
    ReportingStatus.failed || ReportingStatus.accessDenied => ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            status == ReportingStatus.accessDenied
                ? 'O acesso aos dados de vendas está indisponível.'
                : 'Não foi possível carregar os dados de vendas.',
          ),
          if (status == ReportingStatus.failed)
            TextButton(
              onPressed: onRetry,
              child: const Text('Tentar novamente'),
            ),
        ],
      ),
    ),
    ReportingStatus.ready => const SizedBox.shrink(),
  };
}

class ReportMetric extends StatelessWidget {
  const ReportMetric({
    super.key,
    required this.amount,
    this.prominent = false,
    this.color = recordsBlue,
  });

  final BigInt amount;
  final bool prominent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Text(
      formatBrlCents(amount),
      style: (prominent ? theme.headlineMedium : theme.titleMedium)?.copyWith(
        color: color,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}
