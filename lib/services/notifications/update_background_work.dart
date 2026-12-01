import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/update/data/update_check_runner.dart';

const _taskName = 'faciliteUpdateCheck';
const _uniquePeriodic = 'facilite-plus.periodicUpdateCheck';
const _uniqueOneOff = 'facilite-plus.oneOffUpdateCheck';

@pragma('vm:entry-point')
void updateBackgroundCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != _taskName && task != _uniquePeriodic && task != _uniqueOneOff) {
      return false;
    }
    try {
      await UpdateCheckRunner.checkAndNotifyIfNeeded();
      return true;
    } catch (e, st) {
      debugPrint('UpdateBackgroundWork: falha ($e)\n$st');
      return false;
    }
  });
}

abstract final class UpdateBackgroundWork {
  static bool get _supported => !kIsWeb && Platform.isAndroid;

  static Future<void> setup() async {
    if (!_supported) return;
    await Workmanager().initialize(updateBackgroundCallbackDispatcher);
    await ensureScheduled();
  }

  /// Agenda verificação periódica mesmo com o app fechado (Android WorkManager).
  static Future<void> ensureScheduled() async {
    if (!_supported) return;

    await Workmanager().registerPeriodicTask(
      _uniquePeriodic,
      _taskName,
      frequency: const Duration(hours: 1),
      initialDelay: const Duration(minutes: 5),
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );

    await Workmanager().registerOneOffTask(
      _uniqueOneOff,
      _taskName,
      initialDelay: const Duration(minutes: 5),
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
      existingWorkPolicy: ExistingWorkPolicy.replace,
    );
  }
}