import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/employee_record.dart';
import '../../models/payment_method_record.dart';
import '../../models/sale_draft.dart';
import '../../models/sale_record.dart';
import '../../services/sale_mutation_service.dart';
import '../cubits/controllers/sale_actions_cubit.dart';
import '../widgets/sales_date_dialog.dart';
import '../widgets/sales_records_format.dart';

class SaleFormScreen extends StatefulWidget {
  const SaleFormScreen({
    super.key,
    required this.actions,
    required this.employee,
    required this.employees,
    required this.methods,
    required this.today,
    required this.dayAt,
    required this.onClose,
    required this.onSaved,
    required this.onSavingChanged,
    required this.onVerify,
    this.preselectedMethod,
    this.saleId,
    this.recovery,
  });

  final SaleActionsCubit actions;
  final EmployeeRecord? employee;
  final Map<String, EmployeeRecord> employees;
  final List<PaymentMethodRecord> methods;
  final DateTime today;
  final DateTime Function(DateTime) dayAt;
  final VoidCallback onClose;
  final ValueChanged<DateTime> onSaved;
  final ValueChanged<bool> onSavingChanged;
  final VoidCallback onVerify;
  final String? preselectedMethod;
  final String? saleId;
  final SaleChange? recovery;

  @override
  State<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends State<SaleFormScreen> {
  final _product = TextEditingController();
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  int _quantity = 1;
  String? _method;
  DateTime? _day;
  SaleRecord? _original;
  NewSaleIdentity? _identity;
  SaleProblem? _problem;
  bool _loading = false;
  bool _loadFailed = false;
  bool _saving = false;

  bool get _editing => widget.saleId != null || widget.recovery is EditSale;

  @override
  void initState() {
    super.initState();
    switch (widget.recovery) {
      case CreateSale(:final identity, :final draft):
        _identity = identity;
        _populate(draft);
      case EditSale(:final original, :final draft):
        _original = original;
        _populate(draft);
      default:
        _method = widget.preselectedMethod;
        if (_editing) unawaited(_loadSale());
    }
  }

  void _populate(SaleDraft draft) {
    _product.text = draft.productName;
    _amount.text = formatSaleAmount(draft.grossAmount).substring(3);
    _notes.text = draft.notes ?? '';
    _quantity = draft.quantity;
    _method = draft.paymentMethodId;
    _day = draft.day;
  }

  Future<void> _loadSale() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final original = await widget.actions.findSale(widget.saleId!);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _original = original;
        _loadFailed = original == null;
        if (original == null) return;
        _populate(
          SaleDraft(
            productName: original.productName,
            quantity: original.quantity,
            grossAmount: original.grossAmount,
            paymentMethodId: original.paymentMethodId,
            notes: original.notes,
            day: widget.dayAt(original.soldAt),
          ),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  @override
  void dispose() {
    _product.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final date = await showDialog<DateTime>(
      context: context,
      builder: (_) => SalesDateDialog(selectedDay: _day!, today: widget.today),
    );
    if (date != null && mounted) {
      setState(() {
        _day = date;
        _problem = null;
      });
    }
  }

  Future<void> _submit() async {
    final cents = parseSaleAmount(_amount.text);
    final employee = widget.employee;
    final original = _original;
    final method = _method;
    if (_saving || cents == null || method == null) return;
    final draft = SaleDraft(
      productName: _product.text.trim(),
      quantity: _quantity,
      grossAmount: cents,
      paymentMethodId: method,
      notes: _notes.text.trim().isEmpty ? null : _notes.text,
      day: _day,
    );
    final SaleChange change;
    final DateTime destination;
    if (original != null) {
      change = EditSale(original, draft);
      destination = _day ?? widget.dayAt(original.soldAt);
    } else if (employee?.active == true) {
      final identity = _identity ??= widget.actions.allocateSale();
      change = CreateSale(identity, employee!.id, draft);
      destination = widget.dayAt(identity.soldAt);
    } else {
      return;
    }
    setState(() {
      _saving = true;
      _problem = null;
    });
    widget.onSavingChanged(true);
    final problem = await widget.actions.submit(
      change,
      employee: employee,
      methods: widget.methods,
    );
    if (!mounted) return;
    widget.onSavingChanged(false);
    if (problem == null) {
      widget.onSaved(destination);
    } else {
      setState(() {
        _saving = false;
        _problem = problem;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formTheme = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        primary: recordsBlue,
        onPrimary: Colors.white,
        primaryContainer: recordsBlueSurface,
        onPrimaryContainer: recordsInk,
      ),
      textSelectionTheme: theme.textSelectionTheme.copyWith(
        cursorColor: recordsBlue,
        selectionColor: recordsBlue.withValues(alpha: 0.4),
        selectionHandleColor: recordsBlue,
      ),
    );
    return Theme(data: formTheme, child: _buildForm(formTheme));
  }

  Widget _buildForm(ThemeData theme) {
    final colors = theme.colorScheme;
    final original = _original;
    final employee = _editing
        ? widget.employees[original?.employeeId]
        : widget.employee;
    final methods = [
      for (final method in widget.methods)
        if (method.active || method.id == original?.paymentMethodId) method,
      if (original != null &&
          !widget.methods.any((m) => m.id == original.paymentMethodId))
        PaymentMethodRecord(
          id: original.paymentMethodId,
          name: 'Método indisponível',
          active: false,
        ),
    ];
    final stakeholderAvailable = _editing
        ? original != null
        : employee?.active == true;
    final methodAvailable = methods.any(
      (method) =>
          method.id == _method &&
          (method.active || method.id == original?.paymentMethodId),
    );
    final valid =
        stakeholderAvailable &&
        _product.text.trim().isNotEmpty &&
        parseSaleAmount(_amount.text) != null &&
        methodAvailable;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) widget.onClose();
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _editing ? 'Editar venda' : 'Nova venda',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _saving ? null : widget.onClose,
                  tooltip: 'Fechar formulário',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (_loading)
              const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Carregando venda',
                ),
              )
            else if (_loadFailed) ...[
              const Text('Não foi possível carregar a venda.'),
              TextButton(
                onPressed: _loadSale,
                child: const Text('Tentar novamente'),
              ),
            ] else ...[
              if (_editing && _day != null) ...[
                _label('Data da venda'),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    iconColor: colors.primary,
                    alignment: AlignmentDirectional.centerStart,
                  ),
                  onPressed: _saving ? null : _chooseDate,
                  icon: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: Row(
                    children: [
                      Expanded(child: Text(formatSalesDay(_day!))),
                      const Icon(Icons.keyboard_arrow_down, size: 18),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Container(
                color: colors.primaryContainer,
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Funcionário'),
                          Text(
                            employee?.name ?? 'Funcionário indisponível',
                            style: TextStyle(
                              color: employee == null
                                  ? colors.onSurface
                                  : employeeAccent(
                                      employee.color,
                                      surface: colors.primaryContainer,
                                    ),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.lock_outline, size: 18),
                  ],
                ),
              ),
              if (!_editing && employee?.active != true) ...[
                const SizedBox(height: 6),
                Text(saleProblemMessage(SaleProblem.unavailableEmployee)),
                TextButton(
                  onPressed: widget.onVerify,
                  child: const Text('Verificar autorização'),
                ),
              ],
              _label('Nome do produto'),
              TextField(
                controller: _product,
                enabled: !_saving,
                decoration: _input('Nome do produto', 'Ex.: Camiseta'),
                onChanged: (_) => setState(() {}),
              ),
              _label('Quantidade'),
              Row(
                children: [
                  IconButton.outlined(
                    onPressed: !_saving && _quantity > 1
                        ? () => setState(() => _quantity--)
                        : null,
                    tooltip: 'Diminuir quantidade',
                    icon: const Icon(Icons.remove),
                  ),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      label: 'Quantidade: $_quantity',
                      child: Text(
                        '$_quantity',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: !_saving && _quantity < 9223372036854775807
                        ? () => setState(() => _quantity++)
                        : null,
                    tooltip: 'Aumentar quantidade',
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              _label('Valor total da venda'),
              TextField(
                controller: _amount,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _input('Valor total da venda', '0,00').copyWith(
                  prefixText: 'R\$ ',
                  prefixStyle: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                  filled: true,
                  fillColor: colors.primaryContainer,
                  errorText:
                      _amount.text.isNotEmpty &&
                          parseSaleAmount(_amount.text) == null
                      ? 'Informe um valor positivo em reais, como 50,00.'
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              _label('Método de pagamento'),
              if (methods.isEmpty)
                Text(saleProblemMessage(SaleProblem.unavailablePayment))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final method in methods) _paymentChip(method, colors),
                  ],
                ),
              _label('Observação (opcional)'),
              TextField(
                controller: _notes,
                enabled: !_saving,
                minLines: 2,
                maxLines: 5,
                decoration: _input(
                  'Observação (opcional)',
                  'Informações adicionais',
                ),
              ),
              if (_problem case final problem?) ...[
                const SizedBox(height: 10),
                Text(
                  saleProblemMessage(problem),
                  style: TextStyle(color: colors.error),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: valid && !_saving ? _submit : null,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(_editing ? 'Atualizar venda' : 'Registrar venda'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _paymentChip(PaymentMethodRecord method, ColorScheme colors) {
    final selected = _method == method.id;
    final enabled =
        !_saving && (method.active || method.id == _original?.paymentMethodId);
    final foreground = enabled && selected ? colors.onPrimaryContainer : null;
    return ChoiceChip(
      label: Text(method.name),
      selected: selected,
      selectedColor: enabled ? colors.primaryContainer : null,
      labelStyle: foreground == null ? null : TextStyle(color: foreground),
      checkmarkColor: enabled && selected ? colors.primary : null,
      onSelected: enabled ? (_) => setState(() => _method = method.id) : null,
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 13, bottom: 5),
    child: Text(text),
  );

  InputDecoration _input(String label, String hint) => InputDecoration(
    hintText: hint,
    labelText: label,
    floatingLabelBehavior: FloatingLabelBehavior.never,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
  );
}

String saleProblemMessage(SaleProblem problem) => switch (problem) {
  SaleProblem.invalidFields =>
    'Confira os campos obrigatórios e tente novamente.',
  SaleProblem.unavailableEmployee => 'O funcionário vinculado está indisponível. Verifique a autorização ou reconecte-se.',
  SaleProblem.unavailablePayment => 'Selecione um método de pagamento ativo. Reconecte-se se ele estiver indisponível.',
  SaleProblem.invalidDate => 'O horário original é ambíguo ou não existe nessa data. Escolha outra data.',
  SaleProblem.rejected =>
    'Não foi possível salvar a alteração. Confira os dados e tente novamente.',
  SaleProblem.accessDenied => 'O Firestore recusou a alteração. Confira a autorização e o método de pagamento.',
  SaleProblem.alreadyInProgress =>
    'Esta venda já tem uma alteração em andamento.',
};
