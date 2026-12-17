import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/late_fee_policy.dart';

final lateFeePerDayProvider =
    StateNotifierProvider<LateFeePerDayNotifier, double>((ref) {
  return LateFeePerDayNotifier();
});

class LateFeePerDayNotifier extends StateNotifier<double> {
  LateFeePerDayNotifier() : super(LateFeePolicy.perDay) {
    if (!LateFeePolicy.hydrated) {
      _load();
    }
  }

  var _userOverride = false;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (_userOverride) return;
    final raw = prefs.getString(LateFeePolicy.prefKey);
    final value = double.tryParse(raw ?? '') ?? 0;
    LateFeePolicy.apply(value);
    if (!mounted) return;
    state = LateFeePolicy.perDay;
  }

  Future<void> setPerDay(double value) async {
    _userOverride = true;
    LateFeePolicy.apply(value);
    state = LateFeePolicy.perDay;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      LateFeePolicy.prefKey,
      LateFeePolicy.perDay.toStringAsFixed(2),
    );
  }
}
