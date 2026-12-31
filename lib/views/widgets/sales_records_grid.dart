import 'dart:math' as math;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../models/employee_record.dart';
import '../../models/payment_method_record.dart';
import '../../models/sale_record.dart';
import '../../models/sales_column.dart';
import 'sales_records_format.dart';

const _gridLine = Color(0xFF9DA7B0);
const _cellLine = Color(0xFFD6DADE);
const _headerSurface = Color(0xFFF1F3F5);
const _muted = Color(0xFF58616B);

class SalesRecordsGrid extends StatefulWidget {
  const SalesRecordsGrid({
    super.key,
    required this.columns,
    required this.employees,
    required this.onReorder,
    required this.onDetails,
  });

  final List<SalesColumn> columns;
  final Map<String, EmployeeRecord> employees;
  final void Function(String source, String target) onReorder;
  final void Function(String saleId) onDetails;

  @override
  State<SalesRecordsGrid> createState() => _SalesRecordsGridState();
}

class _SalesRecordsGridState extends State<SalesRecordsGrid> {
  final _horizontal = ScrollController();

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final columns = widget.columns;
    final largestColumn = columns.fold<int>(
      0,
      (largest, column) => math.max(largest, column.sales.length),
    );
    final rowCount = largestColumn + 1;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final extraInfoSpace = math.max(0.0, (scale - 1) * 40);
    final pendingRows = <int>{};
    for (final column in columns) {
      for (var row = 0; row < column.sales.length; row++) {
        if (column.sales[row].hasPendingWrites) pendingRows.add(row);
      }
    }
    final rowHeights = [
      for (var row = 0; row < rowCount; row++)
        92.0 + extraInfoSpace + (pendingRows.contains(row) ? 34 * scale : 0),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(156.0, constraints.maxWidth / columns.length);
        return Scrollbar(
          controller: _horizontal,
          thumbVisibility: width * columns.length > constraints.maxWidth,
          child: SingleChildScrollView(
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width * columns.length,
              height: constraints.maxHeight,
              child: SingleChildScrollView(
                key: const PageStorageKey('sales-records-vertical'),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var index = 0; index < columns.length; index++)
                      _buildColumn(index, width, rowHeights),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildColumn(int index, double width, List<double> rowHeights) {
    final column = widget.columns[index];
    const actionLeft = CustomSemanticsAction(
      label: 'Mover coluna para a esquerda',
    );
    const actionRight = CustomSemanticsAction(
      label: 'Mover coluna para a direita',
    );
    return SizedBox(
      key: ValueKey(column.id),
      width: width,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            right: index < widget.columns.length - 1
                ? const BorderSide(color: _gridLine, width: 2)
                : BorderSide.none,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DragTarget<String>(
              onWillAcceptWithDetails: (details) => details.data != column.id,
              onAcceptWithDetails: (details) =>
                  widget.onReorder(details.data, column.id),
              builder: (context, candidates, _) {
                final header = _ColumnHeader(
                  method: column.method,
                  highlighted: candidates.isNotEmpty,
                );
                return Semantics(
                  header: true,
                  customSemanticsActions: {
                    if (index > 0)
                      actionLeft: () => widget.onReorder(
                        column.id,
                        widget.columns[index - 1].id,
                      ),
                    if (index < widget.columns.length - 1)
                      actionRight: () => widget.onReorder(
                        column.id,
                        widget.columns[index + 1].id,
                      ),
                  },
                  child: LongPressDraggable<String>(
                    data: column.id,
                    axis: Axis.horizontal,
                    maxSimultaneousDrags: widget.columns.length > 1 ? 1 : 0,
                    feedback: Material(
                      elevation: 4,
                      child: SizedBox(width: width, child: header),
                    ),
                    childWhenDragging: Opacity(opacity: 0.4, child: header),
                    child: header,
                  ),
                );
              },
            ),
            for (var row = 0; row < rowHeights.length; row++)
              Container(
                height: rowHeights[row],
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: _gridLine, width: 2),
                  ),
                ),
                child: row < column.sales.length
                    ? _SaleCell(
                        sale: column.sales[row],
                        employee:
                            widget.employees[column.sales[row].employeeId],
                        onTap: () => widget.onDetails(column.sales[row].id),
                      )
                    : _EmptyCell(
                        showShortcut:
                            column.method?.active == true &&
                            row == column.sales.length,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ColumnHeader extends StatelessWidget {
  const _ColumnHeader({required this.method, required this.highlighted});

  final PaymentMethodRecord? method;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height:
          54 + math.max(0.0, MediaQuery.textScalerOf(context).scale(28) - 28),
      decoration: BoxDecoration(
        color: highlighted ? const Color(0xFFDFEBFF) : _headerSurface,
        border: const Border(bottom: BorderSide(color: _gridLine, width: 2)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.drag_indicator, size: 15, color: _muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              method?.name ?? 'Método indisponível',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: recordsInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SaleCell extends StatelessWidget {
  const _SaleCell({
    required this.sale,
    required this.employee,
    required this.onTap,
  });

  final SaleRecord sale;
  final EmployeeRecord? employee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final seller = employee?.shortName ?? '—';
    final price = formatSaleAmount(sale.grossAmount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label:
                '${employee?.name ?? 'Funcionário indisponível'}, '
                '${sale.quantity} × ${sale.productName}, $price'
                '${sale.hasPendingWrites ? ', aguardando sincronização' : ''}',
            child: InkWell(
              onTap: onTap,
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '$seller ',
                                    style: TextStyle(
                                      color: employeeAccent(employee?.color),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextSpan(
                                    text:
                                        '${sale.quantity} ${sale.productName}',
                                  ),
                                ],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: recordsInk,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            fit: FlexFit.loose,
                            child: Text(
                              price,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontSize: 13,
                                color: recordsInk,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (sale.hasPendingWrites)
                        const Text(
                          'Aguardando sincronização',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _muted, fontSize: 11),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const Divider(height: 1, color: _cellLine),
        const SizedBox(
          height: 44,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _UnavailableAction(Icons.edit_outlined, 'Editar venda'),
              ),
              VerticalDivider(width: 1, color: _cellLine),
              Expanded(
                child: _UnavailableAction(
                  Icons.delete_outline,
                  'Excluir venda',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyCell extends StatelessWidget {
  const _EmptyCell({required this.showShortcut});

  final bool showShortcut;

  @override
  Widget build(BuildContext context) => showShortcut
      ? const _UnavailableAction(Icons.add, 'Nova venda', showLabel: true)
      : const SizedBox.shrink();
}

class _UnavailableAction extends StatelessWidget {
  const _UnavailableAction(this.icon, this.label, {this.showLabel = false});

  final IconData icon;
  final String label;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      enabled: false,
      child: ExcludeSemantics(
        child: Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              Icon(icon, color: _muted, size: 17),
              if (showLabel) Text(label, style: const TextStyle(color: _muted)),
            ],
          ),
        ),
      ),
    );
  }
}
