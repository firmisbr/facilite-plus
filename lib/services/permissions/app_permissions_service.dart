import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../notifications/local_notification_service.dart';

/// Permissões necessárias para lembretes, atualizações OTA e tarefas em segundo plano.
class AppPermissionsSnapshot {
  const AppPermissionsSnapshot({
    required this.notificationsGranted,
    required this.exactAlarmsGranted,
    required this.batteryUnrestricted,
    required this.installPackagesGranted,
    required this.platformIsAndroid,
  });

  final bool notificationsGranted;
  final bool exactAlarmsGranted;
  final bool batteryUnrestricted;
  final bool installPackagesGranted;
  final bool platformIsAndroid;

  bool get allReady {
    if (kIsWeb) return true;
    if (Platform.isIOS) return notificationsGranted;
    if (!platformIsAndroid) return notificationsGranted;
    return notificationsGranted &&
        exactAlarmsGranted &&
        batteryUnrestricted &&
        installPackagesGranted;
  }

  List<String> get missingLabels {
    final items = <String>[];
    if (!notificationsGranted) {
      items.add('Notificações (avisos e atualizações)');
    }
    if (platformIsAndroid) {
      if (!exactAlarmsGranted) {
        items.add('Alarmes exatos (horário do lembrete)');
      }
      if (!batteryUnrestricted) {
        items.add('Sem restrição de bateria (app fechado)');
      }
      if (!installPackagesGranted) {
        items.add('Instalar atualizações do app');
      }
    }
    return items;
  }
}

abstract final class AppPermissionsService {
  static bool get _android => !kIsWeb && Platform.isAndroid;

  static Future<AppPermissionsSnapshot> evaluate() async {
    if (kIsWeb) {
      return const AppPermissionsSnapshot(
        notificationsGranted: true,
        exactAlarmsGranted: true,
        batteryUnrestricted: true,
        installPackagesGranted: true,
        platformIsAndroid: false,
      );
    }

    // Desktop: sem fluxo de permissões do celular.
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return const AppPermissionsSnapshot(
        notificationsGranted: true,
        exactAlarmsGranted: true,
        batteryUnrestricted: true,
        installPackagesGranted: true,
        platformIsAndroid: false,
      );
    }

    if (Platform.isIOS) {
      final notif = await ph.Permission.notification.status;
      return AppPermissionsSnapshot(
        notificationsGranted: notif.isGranted,
        exactAlarmsGranted: true,
        batteryUnrestricted: true,
        installPackagesGranted: true,
        platformIsAndroid: false,
      );
    }

    if (_android) {
      final notif = await ph.Permission.notification.status;
      final exact = await ph.Permission.scheduleExactAlarm.status;
      final battery = await ph.Permission.ignoreBatteryOptimizations.status;
      final install = await ph.Permission.requestInstallPackages.status;
      return AppPermissionsSnapshot(
        notificationsGranted: notif.isGranted,
        exactAlarmsGranted: exact.isGranted,
        batteryUnrestricted: battery.isGranted,
        installPackagesGranted: install.isGranted,
        platformIsAndroid: true,
      );
    }

    return const AppPermissionsSnapshot(
      notificationsGranted: true,
      exactAlarmsGranted: true,
      batteryUnrestricted: true,
      installPackagesGranted: true,
      platformIsAndroid: false,
    );
  }

  /// Solicita, na ordem, todas as permissões do app no celular.
  static Future<AppPermissionsSnapshot> requestAll() async {
    if (kIsWeb) return evaluate();

    await LocalNotificationService.ensureInitialized();

    if (Platform.isIOS) {
      await ph.Permission.notification.request();
      await LocalNotificationService.requestPermissions();
      return evaluate();
    }

    if (_android) {
      await ph.Permission.notification.request();
      await ph.Permission.scheduleExactAlarm.request();
      await ph.Permission.ignoreBatteryOptimizations.request();
      await ph.Permission.requestInstallPackages.request();
      await LocalNotificationService.requestPermissions();
      return evaluate();
    }

    await LocalNotificationService.requestPermissions();
    return evaluate();
  }

  static Future<void> openSystemSettings() => ph.openAppSettings();
}