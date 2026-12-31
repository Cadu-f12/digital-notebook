import 'dart:math' as math;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../models/employee_record.dart';
import '../../models/payment_method_record.dart';
import '../../models/sale_record.dart';
import '../../models/sales_column.dart';
import 'sales_records_format.dart';

const _gridLine = Color(0xFFAAB9CD);
const _cellLine = Color(0xFFDBE4EF);
const _headerSurface = Color(0xFFF0F5FD);
const _headerDragSurface = Color(0xFFDFEBFF);
const _muted = Color(0xFF58616B);
const _frameBorderWidth = 1.0;

class SalesRecordsGrid extends StatefulWidget {
  const SalesRecordsGrid({
    super.key,
    required this.columns,
    required this.employees,
    required this.onReorder,
    required this.onDetails,
    this.confirmedSaleIds = const {},
    this.onAdd,
    this.onEdit,
    this.onDelete,
  });

  final List<SalesColumn> columns;
  final Map<String, EmployeeRecord> employees;
  final Set<String> confirmedSaleIds;
  final void Function(String source, String target) onReorder;
  final void Function(String saleId) onDetails;
  final ValueChanged<String>? onAdd;
  final ValueChanged<String>? onEdit;
  final ValueChanged<String>? onDelete;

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
    if (columns.isEmpty) return const SizedBox.shrink();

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
        if (_isPending(column.sales[row])) pendingRows.add(row);
      }
    }
    final rowHeights = [
      for (var row = 0; row < rowCount; row++)
        92.0 + extraInfoSpace + (pendingRows.contains(row) ? 34 * scale : 0),
    ];
    final headerHeight =
        54.0 + math.max(0.0, MediaQuery.textScalerOf(context).scale(28) - 28);
    final contentHeight =
        headerHeight + rowHeights.fold(0.0, (total, row) => total + row);

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = math.max(
          0.0,
          constraints.maxWidth - 2 * _frameBorderWidth,
        );
        final minimumColumnWidth = columns.length <= 2 ? 146.0 : 156.0;
        final scrollsHorizontally =
            minimumColumnWidth * columns.length > viewportWidth;
        final gridWidth = scrollsHorizontally
            ? minimumColumnWidth * columns.length
            : viewportWidth;
        final columnWidth = gridWidth / columns.length;
        final frameHeight = math.min(
          constraints.maxHeight,
          contentHeight + 2 * _frameBorderWidth,
        );
        if (viewportWidth == 0 || frameHeight <= 2 * _frameBorderWidth) {
          return const SizedBox.shrink();
        }
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: constraints.maxWidth,
            height: frameHeight,
            child: Material(
              color: Colors.white,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                side: BorderSide(color: _gridLine, width: _frameBorderWidth),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(_frameBorderWidth),
                child: Scrollbar(
                  controller: _horizontal,
                  thumbVisibility: scrollsHorizontally,
                  child: SingleChildScrollView(
                    controller: _horizontal,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: gridWidth,
                      height: frameHeight - 2 * _frameBorderWidth,
                      child: SingleChildScrollView(
                        key: const PageStorageKey('sales-records-vertical'),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var index = 0; index < columns.length; index++)
                              _buildColumn(
                                index,
                                columnWidth,
                                headerHeight,
                                rowHeights,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // The query can still report pending metadata after the write is acknowledged.
  bool _isPending(SaleRecord sale) =>
      sale.hasPendingWrites && !widget.confirmedSaleIds.contains(sale.id);

  Widget _buildColumn(
    int index,
    double width,
    double headerHeight,
    List<double> rowHeights,
  ) {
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
                  height: headerHeight,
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
              SizedBox(
                height: rowHeights[row],
                child: _buildCell(column, row, rowHeights.length),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCell(SalesColumn column, int row, int rowCount) {
    final sale = row < column.sales.length ? column.sales[row] : null;
    final active = column.method?.active == true;
    return Material(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: sale != null
                ? _SaleCell(
                    sale: sale,
                    pending: _isPending(sale),
                    employee: widget.employees[sale.employeeId],
                    onTap: () => widget.onDetails(sale.id),
                    onEdit: widget.onEdit == null
                        ? null
                        : () => widget.onEdit!(sale.id),
                    onDelete: widget.onDelete == null
                        ? null
                        : () => widget.onDelete!(sale.id),
                  )
                : _EmptyCell(
                    onTap: active && widget.onAdd != null
                        ? () => widget.onAdd!(column.id)
                        : null,
                    showShortcut: active && row == column.sales.length,
                  ),
          ),
          if (row < rowCount - 1)
            const Divider(height: 2, thickness: 2, color: _gridLine),
        ],
      ),
    );
  }
}

class _ColumnHeader extends StatelessWidget {
  const _ColumnHeader({
    required this.method,
    required this.height,
    required this.highlighted,
  });

  final PaymentMethodRecord? method;
  final double height;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: highlighted ? _headerDragSurface : _headerSurface,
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
    required this.pending,
    required this.employee,
    required this.onTap,
    this.onEdit,
    this.onDelete,
  });

  final SaleRecord sale;
  final bool pending;
  final EmployeeRecord? employee;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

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
                '${pending ? ', aguardando sincronização' : ''}',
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
                      _buildSaleSummary(seller, price),
                      if (pending)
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
        SizedBox(
          height: 44,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _CellAction(
                  Icons.edit_outlined,
                  'Editar venda',
                  onTap: onEdit,
                ),
              ),
              const VerticalDivider(width: 1, color: _cellLine),
              Expanded(
                child: _CellAction(
                  Icons.delete_outline,
                  'Excluir venda',
                  onTap: onDelete,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSaleSummary(String seller, String price) {
    return LayoutBuilder(
      builder: (context, constraints) => Row(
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
                  TextSpan(text: '${sale.quantity} ${sale.productName}'),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: recordsInk),
            ),
          ),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.62),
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
    );
  }
}

class _EmptyCell extends StatelessWidget {
  const _EmptyCell({required this.showShortcut, this.onTap});

  final bool showShortcut;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => showShortcut
      ? _CellAction(Icons.add, 'Nova venda', showLabel: true, onTap: onTap)
      : onTap != null
      ? Semantics(
          label: 'Nova venda',
          button: true,
          child: InkWell(onTap: onTap),
        )
      : const SizedBox.shrink();
}

class _CellAction extends StatelessWidget {
  const _CellAction(
    this.icon,
    this.label, {
    this.showLabel = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool showLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Icon(icon, color: _muted, size: 17),
                if (showLabel)
                  Text(label, style: const TextStyle(color: _muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
