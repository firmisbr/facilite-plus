import '../../../services/notifications/local_notification_service.dart';
import '../../../services/notifications/notification_messages.dart';
import '../data/update_notified_store.dart';
import 'app_update_info.dart';

/// Dispara notificação local quando há APK mais novo no manifesto.
abstract final class UpdateNotification {
  static const notificationId = 3000;
  static const payload = 'open_updates';

  static Future<void> maybeNotify(UpdateCheckResult result) async {
    if (!result.hasUpdate) return;
    final info = result.info;
    if (info == null) return;

    final last = await UpdateNotifiedStore.lastNotifiedVersion();
    if (last == info.version) return;

    final copy = NotificationMessages.updateAvailable(
      version: info.version,
      changelog: info.changelog,
    );

    await LocalNotificationService.showNow(
      id: notificationId,
      title: copy.title,
      body: copy.body,
      summary: copy.summary,
      payload: payload,
      channel: LocalNotificationChannel.updates,
    );

    await UpdateNotifiedStore.markNotified(info.version);
  }
}
