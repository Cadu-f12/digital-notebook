import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reporting.dart';
import 'sales_date_dialog.dart';
import 'sales_records_format.dart';

String reportPeriodLabel(ReportPeriod period) => switch (period) {
  ReportPeriod.day => 'Dia',
  ReportPeriod.month => 'Mês',
  ReportPeriod.year => 'Ano',
};

Future<DateTime?> showReportPeriodDialog(
  BuildContext context, {
  required ReportPeriod period,
  required DateTime date,
  required DateTime today,
}) => showDialog<DateTime>(
  context: context,
  builder: (_) => period == ReportPeriod.day
      ? SalesDateDialog(
          selectedDay: date,
          today: today,
          confirmColor: recordsBlue,
        )
      : _ReportPeriodDialog(period: period, date: date, today: today),
);

class _ReportPeriodDialog extends StatefulWidget {
  const _ReportPeriodDialog({
    required this.period,
    required this.date,
    required this.today,
  });

  final ReportPeriod period;
  final DateTime date;
  final DateTime today;

  @override
  State<_ReportPeriodDialog> createState() => _ReportPeriodDialogState();
}

class _ReportPeriodDialogState extends State<_ReportPeriodDialog> {
  late DateTime _selected = widget.period.startOf(widget.date);
  late int _firstYear = _pageFor(_selected.year);

  bool get _pickingMonth => widget.period == ReportPeriod.month;
  int get _pageSize => _pickingMonth ? 1 : 12;

  int _pageFor(int year) => _pickingMonth ? year : ((year - 1) ~/ 12) * 12 + 1;

  void _chooseCurrentPeriod() => setState(() {
    _selected = widget.period.startOf(widget.today);
    _firstYear = _pageFor(_selected.year);
  });

  @override
  Widget build(BuildContext context) {
    final lastYear = (_firstYear + _pageSize - 1).clamp(
      ReportPeriod.firstYear,
      ReportPeriod.lastYear,
    );
    final dates = _pickingMonth
        ? [
            for (var month = 1; month <= 12; month++)
              DateTime.utc(_firstYear, month),
          ]
        : [
            for (var year = _firstYear; year <= lastYear; year++)
              DateTime.utc(year),
          ];
    return AlertDialog(
      scrollable: true,
      title: Text(_pickingMonth ? 'Selecionar mês' : 'Selecionar ano'),
      content: SizedBox(
        width: 330,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: _pickingMonth ? 'Ano anterior' : 'Anos anteriores',
                  onPressed: _firstYear <= ReportPeriod.firstYear
                      ? null
                      : () => setState(() => _firstYear -= _pageSize),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    _pickingMonth ? '$_firstYear' : '$_firstYear – $lastYear',
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: _pickingMonth ? 'Próximo ano' : 'Próximos anos',
                  onPressed: lastYear >= ReportPeriod.lastYear
                      ? null
                      : () => setState(() => _firstYear += _pageSize),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                for (final date in dates)
                  ChoiceChip(
                    label: Text(
                      _pickingMonth
                          ? DateFormat.MMM('pt_BR').format(date)
                          : '${date.year}',
                    ),
                    selected: date == _selected,
                    onSelected: (_) => setState(() => _selected = date),
                  ),
              ],
            ),
            TextButton(
              onPressed: _chooseCurrentPeriod,
              child: Text(_pickingMonth ? 'Mês atual' : 'Ano atual'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selected),
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}
