import 'package:material_ui/material_ui.dart';

import '../../models/employee_record.dart';
import '../../models/payment_method_record.dart';
import '../../models/sale_record.dart';
import '../../services/sale_mutation_service.dart';
import 'sales_records_format.dart';

class DeleteSaleDialog extends StatefulWidget {
  const DeleteSaleDialog({
    super.key,
    required this.sale,
    required this.employee,
    required this.method,
    required this.onConfirm,
  });

  final SaleRecord sale;
  final EmployeeRecord? employee;
  final PaymentMethodRecord? method;
  final Future<SaleProblem?> Function() onConfirm;

  @override
  State<DeleteSaleDialog> createState() => _DeleteSaleDialogState();
}

class _DeleteSaleDialogState extends State<DeleteSaleDialog> {
  bool _submitting = false;
  bool _failed = false;

  Future<void> _confirm() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _failed = false;
    });
    final error = await widget.onConfirm();
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        _submitting = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const surface = Color(0xFFF1F3F5);
    final sale = widget.sale;
    final employee = widget.employee;
    final method = widget.method;
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        backgroundColor: Colors.white,
        title: Row(
          children: [
            const Icon(Icons.delete_outline),
            const SizedBox(width: 8),
            const Expanded(child: Text('Excluir venda?')),
            IconButton(
              tooltip: 'Fechar confirmação',
              onPressed: _submitting ? null : () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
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
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        Text(
                          employee?.name ?? 'Funcionário indisponível',
                          style: TextStyle(
                            color: employeeAccent(
                              employee?.color,
                              surface: surface,
                            ),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(method?.name ?? 'Método indisponível'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text('Deseja excluir este registro de venda?'),
              const SizedBox(height: 4),
              const Text(
                'Esta venda será excluída permanentemente.',
                style: TextStyle(fontSize: 13, color: Color(0xFF58616B)),
              ),
              if (_failed) ...[
                const SizedBox(height: 8),
                Text(
                  'Não foi possível excluir a venda. Tente novamente.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: _submitting ? null : () => Navigator.pop(context),
            child: const Text('Não'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: recordsInk),
            onPressed: _submitting ? null : _confirm,
            child: _submitting
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Sim, excluir'),
          ),
        ],
      ),
    );
  }
}
