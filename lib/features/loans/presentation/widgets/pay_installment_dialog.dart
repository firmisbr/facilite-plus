import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/utils/br_currency_input_formatter.dart';
import '../../../../shared/widgets/app_date_picker.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../domain/late_fee_calculator.dart';
import '../../domain/loan_installment_status.dart';
import '../../domain/loan_simulator.dart';

class PayInstallmentResult {
  const PayInstallmentResult({
    required this.paidOn,
    required this.lateFee,
  });

  final DateTime paidOn;
  final double lateFee;
}

class PayInstallmentDialog extends StatefulWidget {
  const PayInstallmentDialog({
    super.key,
    required this.item,
    required this.lateFeePerDay,
  });

  final LoanInstallmentItem item;
  final double lateFeePerDay;

  static Future<PayInstallmentResult?> show(
    BuildContext context,
    LoanInstallmentItem item, {
    required double lateFeePerDay,
  }) {
    return showDialog<PayInstallmentResult>(
      context: context,
      builder: (ctx) => PayInstallmentDialog(
        item: item,
        lateFeePerDay: lateFeePerDay,
      ),
    );
  }

  @override
  State<PayInstallmentDialog> createState() => _PayInstallmentDialogState();
}

class _PayInstallmentDialogState extends State<PayInstallmentDialog> {
  late final TextEditingController _dateController;
  late final TextEditingController _lateFeeController;
  late DateTime _selectedDate;
  bool _chargeLateFee = true;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _dateController = TextEditingController(
      text: AppDatePicker.formatMedium(_selectedDate),
    );
    _lateFeeController = TextEditingController();
    _syncSuggestedFee();
    _lateFeeController.addListener(_onLateFeeEdited);
  }

  void _onLateFeeEdited() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _dateController.dispose();
    _lateFeeController.removeListener(_onLateFeeEdited);
    _lateFeeController.dispose();
    super.dispose();
  }

  int get _daysLate => LateFeeCalculator.daysLate(
        dueDate: widget.item.dueDate,
        paidOn: _selectedDate,
      );

  double get _suggestedFee => LateFeeCalculator.suggestedFee(
        daysLate: _daysLate,
        feePerDay: widget.lateFeePerDay,
      );

  bool get _showLateFee => _daysLate > 0 && widget.lateFeePerDay > 0;

  void _syncSuggestedFee() {
    final fee = _chargeLateFee ? _suggestedFee : 0.0;
    _lateFeeController.text = fee <= 0
        ? ''
        : LoanSimulator.amountForCurrencyInput(fee.toStringAsFixed(2));
  }

  double get _confirmedLateFee {
    if (!_showLateFee || !_chargeLateFee) return 0;
    return LoanSimulator.parseAmount(_lateFeeController.text) ?? 0;
  }

  Future<void> _pickDate() async {
    final picked = await AppDatePicker.open(
      context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Data do pagamento',
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateController.text = AppDatePicker.formatMedium(picked);
        if (!_showLateFee) _chargeLateFee = true;
        _syncSuggestedFee();
      });
    }
  }

  void _confirm() {
    Navigator.pop(
      context,
      PayInstallmentResult(
        paidOn: _selectedDate,
        lateFee: _confirmedLateFee,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final lateFee = _confirmedLateFee;
    final total = item.amount + lateFee;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: const Icon(
                      LucideIcons.circle_check,
                      color: AppColors.accent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Registrar pagamento',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Parcela ${item.number}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                            color: context.appTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(color: context.appTheme.border),
                ),
                child: Column(
                  children: [
                    Text(
                      'Valor da parcela',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: context.appTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      LoanSimulator.formatMoney(item.amount),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Vencimento ${LoanSimulator.formatDate(item.dueDate)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.appTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _dateController,
                label: 'Data do pagamento',
                readOnly: true,
                onTap: _pickDate,
                suffixIcon: const Icon(Icons.calendar_today_outlined),
              ),
              if (_showLateFee) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '$_daysLate dia(s) em atraso',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Sugestão: ${LoanSimulator.formatMoney(_suggestedFee)} '
                        '(${LoanSimulator.formatMoney(widget.lateFeePerDay)} × $_daysLate).',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: context.appTheme.textSecondary,
                              height: 1.35,
                            ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Cobrar juros de atraso'),
                        value: _chargeLateFee,
                        activeThumbColor: AppColors.accent,
                        onChanged: (value) {
                          setState(() {
                            _chargeLateFee = value;
                            _syncSuggestedFee();
                          });
                        },
                      ),
                      if (_chargeLateFee)
                        AppTextField(
                          controller: _lateFeeController,
                          label: 'Valor do atraso',
                          keyboardType: TextInputType.number,
                          prefixText: 'R\$ ',
                          inputFormatters: const [BrCurrencyInputFormatter()],
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Total a receber: ${LoanSimulator.formatMoney(total)}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _confirm,
                      icon: const Icon(LucideIcons.check, size: 18),
                      label: const Text('Confirmar'),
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

class UndoInstallmentPaymentDialog extends StatelessWidget {
  const UndoInstallmentPaymentDialog({super.key, required this.item});

  final LoanInstallmentItem item;

  static Future<bool> show(BuildContext context, LoanInstallmentItem item) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => UndoInstallmentPaymentDialog(item: item),
    ).then((v) => v ?? false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: const Icon(
                      LucideIcons.undo_2,
                      color: AppColors.warning,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Desfazer pagamento?',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Parcela ${item.number}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                            color: context.appTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'A parcela volta a ficar em aberto. O registro de pagamento '
                'será removido.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: context.appTheme.textSecondary,
                ),
              ),
              if (item.paidDate != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: context.appTheme.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.calendar,
                        size: 16,
                        color: AppColors.accent,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Pago em ${LoanSimulator.formatDate(item.paidDate!)}',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.error,
                      ),
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Desfazer'),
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
