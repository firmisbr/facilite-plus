/// Juros de atraso: valor fixo por dia civil após o vencimento.
abstract final class LateFeeCalculator {
  static int daysLate({
    required DateTime dueDate,
    required DateTime paidOn,
  }) {
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final paid = DateTime(paidOn.year, paidOn.month, paidOn.day);
    final days = paid.difference(due).inDays;
    return days > 0 ? days : 0;
  }

  static double suggestedFee({
    required int daysLate,
    required double feePerDay,
  }) {
    if (daysLate <= 0 || feePerDay <= 0) return 0;
    return _roundMoney(daysLate * feePerDay);
  }

  static double _roundMoney(double value) =>
      (value * 100).roundToDouble() / 100;
}
