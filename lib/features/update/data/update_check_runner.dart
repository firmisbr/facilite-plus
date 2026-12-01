import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../services/notifications/local_notification_service.dart';
import '../../../services/supabase/supabase_service.dart';
import '../domain/update_notification.dart';
import '../domain/update_service.dart';
import 'update_repository.dart';

/// Verifica o manifesto OTA e dispara notificação local, se houver versão nova.
abstract final class UpdateCheckRunner {
  static Future<void> checkAndNotifyIfNeeded() async {
    await LocalNotificationService.ensureInitialized();

    if (!Supabase.instance.isInitialized) {
      await initializeSupabase();
    }

    final client = Supabase.instance.client;
    var session = client.auth.currentSession;
    if (session == null) {
      try {
        final refreshed = await client.auth.refreshSession();
        session = refreshed.session;
      } catch (e) {
        debugPrint('UpdateCheckRunner: sem sessão em background ($e)');
        return;
      }
    }
    if (session == null) return;

    final result =
        await UpdateService(UpdateRepository(client)).check();
    await UpdateNotification.maybeNotify(result);
  }
}