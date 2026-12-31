import 'package:material_ui/material_ui.dart';

import '../../models/employee_record.dart';
import '../../models/payment_method_record.dart';
import '../../models/sale_record.dart';
import 'sales_records_format.dart';

class SaleDetailsDialog extends StatelessWidget {
  const SaleDetailsDialog({
    super.key,
    required this.sale,
    required this.employee,
    required this.method,
    required this.day,
  });

  final SaleRecord sale;
  final EmployeeRecord? employee;
  final PaymentMethodRecord? method;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final notes = sale.notes;
    final accent = employeeAccent(employee?.color);
    const summarySurface = Color(0xFFF1F3F5);
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Detalhes da venda',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar detalhes',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: summarySurface,
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          '${sale.quantity} × ${sale.productName}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          formatSaleAmount(sale.grossAmount),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _detail(
                      'Funcionário',
                      employee?.name ?? 'Funcionário indisponível',
                      color: employeeAccent(
                        employee?.color,
                        surface: summarySurface,
                      ),
                    ),
                    _detail('Pagamento', method?.name ?? 'Método indisponível'),
                    _detail('Data', formatSalesDate(day)),
                  ],
                ),
              ),
              if (notes != null && notes.trim().isNotEmpty) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Icon(Icons.notes_outlined, color: accent),
                    const SizedBox(width: 8),
                    Text(
                      'Observação',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Color.lerp(Colors.white, accent, 0.07),
                    border: Border(left: BorderSide(color: accent, width: 3)),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Text(notes),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: recordsInk),
                onPressed: () => Navigator.pop(context),
                child: const Text('Fechar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detail(String label, String value, {Color color = recordsInk}) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label)),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
