import 'package:material_ui/material_ui.dart';

import 'sales_records_format.dart';

class SalesMonthGrid extends StatelessWidget {
  const SalesMonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.selectedDays,
    required this.onDayPressed,
  });

  final DateTime month;
  final DateTime today;
  final Set<DateTime> selectedDays;
  final ValueChanged<DateTime> onDayPressed;

  @override
  Widget build(BuildContext context) {
    final first = DateTime.utc(month.year, month.month);
    final days = DateTime.utc(month.year, month.month + 1, 0).day;
    return Column(
      children: [
        Row(
          children: [
            for (final initial in const ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'])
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
            for (var i = 0; i < first.weekday % 7; i++) const SizedBox.shrink(),
            for (var i = 1; i <= days; i++)
              _buildDay(DateTime.utc(month.year, month.month, i)),
          ],
        ),
      ],
    );
  }

  Widget _buildDay(DateTime day) {
    final selected = selectedDays.contains(day);
    final isToday = day == today;
    return Semantics(
      button: true,
      selected: selected,
      label: isToday ? '${formatSalesDay(day)}, hoje' : formatSalesDay(day),
      child: Material(
        color: selected ? recordsBlue : Colors.white,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onDayPressed(day),
          child: ExcludeSemantics(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '${day.day}',
                  style: TextStyle(
                    color: selected ? Colors.white : recordsInk,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.normal,
                  ),
                ),
                if (isToday)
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
