import 'package:material_ui/material_ui.dart';

import 'sales_month_grid.dart';
import 'sales_records_format.dart';

class SalesDateDialog extends StatefulWidget {
  const SalesDateDialog({
    super.key,
    required this.selectedDay,
    required this.today,
    this.confirmColor = recordsInk,
  });

  final DateTime selectedDay;
  final DateTime today;
  final Color confirmColor;

  @override
  State<SalesDateDialog> createState() => _SalesDateDialogState();
}

class _SalesDateDialogState extends State<SalesDateDialog> {
  late DateTime _selected = widget.selectedDay;
  late DateTime _month = DateTime.utc(_selected.year, _selected.month);

  void _changeMonth(int offset) => setState(() {
    _month = DateTime.utc(_month.year, _month.month + offset);
  });

  void _selectToday() => setState(() {
    _selected = widget.today;
    _month = DateTime.utc(_selected.year, _selected.month);
  });

  @override
  Widget build(BuildContext context) {
    final monthLabel = MaterialLocalizations.of(context)
        .formatMonthYear(_month);
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Selecionar data',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Fechar',
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: () => _changeMonth(-1),
                    tooltip: 'Mês anterior',
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      monthLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _changeMonth(1),
                    tooltip: 'Próximo mês',
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              SalesMonthGrid(
                month: _month,
                today: widget.today,
                selectedDays: {_selected},
                onDayPressed: (day) => setState(() => _selected = day),
              ),
              OutlinedButton(
                onPressed: _selectToday,
                child: const Text('Hoje'),
              ),
              const Divider(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: widget.confirmColor,
                      ),
                      onPressed: () => Navigator.pop(context, _selected),
                      child: const Text('Confirmar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
