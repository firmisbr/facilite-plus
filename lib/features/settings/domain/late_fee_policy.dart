/// Juros fixos por dia de atraso (preferência local do aparelho).
abstract final class LateFeePolicy {
  static const prefKey = 'late_fee_per_day';

  static double perDay = 0;
  static bool hydrated = false;

  static void apply(double value) {
    perDay = value < 0 ? 0 : value;
    hydrated = true;
  }

  static bool get enabled => perDay > 0;
}
