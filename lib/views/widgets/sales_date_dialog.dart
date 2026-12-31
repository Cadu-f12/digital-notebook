import 'package:material_ui/material_ui.dart';

import 'sales_records_format.dart';

class SalesDateDialog extends StatefulWidget {
  const SalesDateDialog({
    super.key,
    required this.selectedDay,
    required this.today,
  });

  final DateTime selectedDay;
  final DateTime today;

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
    final days = DateTime.utc(_month.year, _month.month + 1, 0).day;
    final leadingCells = _month.weekday % 7;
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
              Row(
                children: [
                  for (final initial in const [
                    'D',
                    'S',
                    'T',
                    'Q',
                    'Q',
                    'S',
                    'S',
                  ])
                    Expanded(child: Text(initial, textAlign: TextAlign.center)),
                ],
              ),
              GridView.count(
                crossAxisCount: 7,
                padding: const EdgeInsets.symmetric(vertical: 4),
                mainAxisSpacing: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < leadingCells; i++)
                    const SizedBox.shrink(),
                  for (var i = 1; i <= days; i++)
                    _buildDay(DateTime.utc(_month.year, _month.month, i)),
                ],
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
                        backgroundColor: recordsInk,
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

  Widget _buildDay(DateTime day) {
    final selected = day == _selected;
    final today = day == widget.today;
    return Semantics(
      selected: selected,
      label: today ? '${formatSalesDay(day)}, hoje' : formatSalesDay(day),
      child: Material(
        color: selected ? recordsBlue : Colors.white,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _selected = day),
          child: ExcludeSemantics(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '${day.day}',
                  style: TextStyle(
                    color: selected ? Colors.white : recordsInk,
                    fontWeight: today ? FontWeight.w700 : FontWeight.normal,
                  ),
                ),
                if (today)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: selected ? Colors.white : recordsBlue,
                        shape: BoxShape.circle,
                      ),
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
