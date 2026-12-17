import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

enum LocalNotificationChannel {
  reminders,
  updates,
}

/// Inicialização e exibição de notificações locais.
abstract final class LocalNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  /// No Windows (plugin v18 sem implementação nativa), o serviço degrada
  /// sem quebrar o boot — show/schedule viram no-op com log.
  static bool _degraded = false;

  /// Definido pelo app depois do [ProviderScope] (navegação ao tocar).
  static void Function(NotificationResponse response)? onNotificationResponse;

  static const AndroidNotificationChannel _remindersChannel =
      AndroidNotificationChannel(
    'facilite_reminders',
    'Lembretes de cobrança',
    description: 'Avisos de parcelas a vencer e em atraso',
    importance: Importance.high,
  );

  static const AndroidNotificationChannel _updatesChannel =
      AndroidNotificationChannel(
    'facilite_updates',
    'Atualizações do app',
    description: 'Avisos quando uma nova versão estiver disponível',
    importance: Importance.high,
  );

  static Future<void> ensureInitialized() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
    } catch (e) {
      debugPrint('LocalNotificationService: timezone fallback UTC ($e)');
      tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
    }

    // flutter_local_notifications 18.x não inclui Windows toast nativo.
    // Mantemos timezone + boot estável; lembretes desktop ficam para upgrade futuro.
    if (!kIsWeb && Platform.isWindows) {
      _degraded = true;
      _initialized = true;
      debugPrint(
        'LocalNotificationService: Windows em modo degradado '
        '(toasts locais não suportados nesta versão do plugin).',
      );
      return;
    }

    try {
      const android = AndroidInitializationSettings('ic_notification');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(android: android, iOS: ios);

      final ok = await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (response) {
          onNotificationResponse?.call(response);
        },
      );
      if (ok != true) {
        debugPrint(
          'LocalNotificationService: initialize retornou $ok — '
          'verifique ic_notification em res/drawable-*',
        );
      }
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_remindersChannel);
      await androidPlugin?.createNotificationChannel(_updatesChannel);
    } catch (e, st) {
      _degraded = true;
      debugPrint('LocalNotificationService: init falhou, degradando ($e)\n$st');
    }

    _initialized = true;
  }

  static Future<String?> consumeLaunchPayload() async {
    await ensureInitialized();
    if (_degraded) return null;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return null;
      return details?.notificationResponse?.payload;
    } catch (e) {
      debugPrint('LocalNotificationService: consumeLaunchPayload falhou ($e)');
      return null;
    }
  }

  static Future<bool> requestPermissions() async {
    await ensureInitialized();
    if (_degraded) return true;
    var granted = true;

    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final notif = await android.requestNotificationsPermission();
        granted = notif ?? true;
        await android.requestExactAlarmsPermission();
      }

      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        final ok = await ios.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        granted = ok ?? granted;
      }
    } catch (e) {
      debugPrint('LocalNotificationService: requestPermissions falhou ($e)');
    }

    return granted;
  }

  static const _brandColor = 0xFF4C6B5A;

  static AndroidNotificationChannel _androidChannel(
    LocalNotificationChannel channel,
  ) {
    return switch (channel) {
      LocalNotificationChannel.reminders => _remindersChannel,
      LocalNotificationChannel.updates => _updatesChannel,
    };
  }

  static NotificationDetails _details({
    required String title,
    required String body,
    String? summary,
    LocalNotificationChannel channel = LocalNotificationChannel.reminders,
  }) {
    final androidChannel = _androidChannel(channel);
    final android = AndroidNotificationDetails(
      androidChannel.id,
      androidChannel.name,
      channelDescription: androidChannel.description,
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_notification',
      largeIcon: const DrawableResourceAndroidBitmap('ic_logo_compact'),
      color: Color(_brandColor),
      colorized: true,
      category: channel == LocalNotificationChannel.updates
          ? AndroidNotificationCategory.status
          : AndroidNotificationCategory.reminder,
      ticker: title,
      subText: summary,
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
        summaryText: summary,
      ),
    );
    final ios = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      subtitle: summary,
    );
    return NotificationDetails(android: android, iOS: ios);
  }

  static Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String? summary,
    String? payload,
    LocalNotificationChannel channel = LocalNotificationChannel.reminders,
  }) async {
    await ensureInitialized();
    if (_degraded) {
      debugPrint('LocalNotificationService: showNow ignorado (degradado) id=$id');
      return;
    }
    try {
      await _plugin.show(
        id,
        title,
        body,
        _details(
          title: title,
          body: body,
          summary: summary,
          channel: channel,
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('LocalNotificationService: showNow falhou ($e)');
    }
  }

  static Future<void> scheduleZoned({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    String? summary,
    String? payload,
    LocalNotificationChannel channel = LocalNotificationChannel.reminders,
  }) async {
    await ensureInitialized();
    if (_degraded) {
      debugPrint(
        'LocalNotificationService: scheduleZoned ignorado (degradado) id=$id',
      );
      return;
    }
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        _details(
          title: title,
          body: body,
          summary: summary,
          channel: channel,
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
    } catch (e) {
      debugPrint('LocalNotificationService: scheduleZoned falhou ($e)');
    }
  }

  static Future<void> cancel(int id) async {
    if (_degraded) return;
    try {
      await _plugin.cancel(id);
    } catch (e) {
      debugPrint('LocalNotificationService: cancel falhou ($e)');
    }
  }

  static Future<void> cancelRange(int fromId, int toId) async {
    for (var id = fromId; id <= toId; id++) {
      await cancel(id);
    }
  }
}
