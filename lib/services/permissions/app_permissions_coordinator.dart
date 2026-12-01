import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/router/app_router.dart';
import '../../features/notifications/notification_reschedule.dart';
import '../../features/permissions/widgets/app_permissions_dialog.dart';
import '../../features/update/presentation/providers/update_providers.dart';
import '../notifications/update_background_work.dart';
import '../supabase/supabase_providers.dart';
import 'app_permissions_service.dart';

const _lastPromptKey = 'app_permissions_prompt_ms';
const _promptCooldown = Duration(hours: 12);

/// Pede permissões ao login e ao voltar ao app se algo ainda faltar.
class AppPermissionsCoordinator with WidgetsBindingObserver {
  AppPermissionsCoordinator(this._ref);

  final Ref _ref;
  bool _busy = false;
  bool _hadSession = false;

  void start() {
    WidgetsBinding.instance.addObserver(this);

    _ref.listen(sessionProvider, (previous, next) {
      final isLoggedIn = next.valueOrNull != null;
      final wasLoggedIn = previous?.valueOrNull != null;
      _hadSession = isLoggedIn;
      if (!isLoggedIn) return;
      if (!wasLoggedIn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(_ensureRealtimePermissions(promptIfMissing: true));
        });
      }
    });

    final session = _ref.read(sessionProvider).valueOrNull;
    if (session != null) {
      _hadSession = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_ensureRealtimePermissions(promptIfMissing: true));
      });
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!_hadSession || _ref.read(sessionProvider).valueOrNull == null) return;
    unawaited(_ensureRealtimePermissions(promptIfMissing: false));
  }

  Future<void> _ensureRealtimePermissions({required bool promptIfMissing}) async {
    if (_busy) return;
    _busy = true;
    try {
      var snapshot = await AppPermissionsService.evaluate();
      if (snapshot.allReady) {
        await _afterPermissionsReady();
        return;
      }

      if (promptIfMissing && await _shouldShowPrompt()) {
        final ctx =
            _ref.read(goRouterProvider).routerDelegate.navigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          final accept = await showAppPermissionsDialog(ctx, snapshot);
          if (accept == true) {
            await _markPromptShown();
            snapshot = await AppPermissionsService.requestAll();
          } else {
            await _markPromptShown();
          }
        } else {
          snapshot = await AppPermissionsService.requestAll();
        }
      } else {
        snapshot = await AppPermissionsService.requestAll();
      }

      if (!snapshot.allReady) {
        final needsSettings = snapshot.missingLabels.isNotEmpty;
        if (needsSettings) {
          final ctx = _ref
              .read(goRouterProvider)
              .routerDelegate
              .navigatorKey
              .currentContext;
          if (ctx != null && ctx.mounted) {
            ScaffoldMessenger.of(ctx).showSnackBar(
              const SnackBar(
                content: Text(
                  'Alguma permissão ainda está bloqueada. '
                  'Ative em Ajustes → Notificações ou nas configurações do Android.',
                ),
                duration: Duration(seconds: 5),
              ),
            );
          }
        }
      }

      await _afterPermissionsReady();
    } finally {
      _busy = false;
    }
  }

  Future<void> _afterPermissionsReady() async {
    await UpdateBackgroundWork.ensureScheduled();
    if (_ref.read(sessionProvider).valueOrNull != null) {
      await rescheduleLoanNotificationsFromRef(_ref);
    }
    _ref.invalidate(updateCheckProvider);
  }

  Future<bool> _shouldShowPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt(_lastPromptKey);
    if (last == null) return true;
    final elapsed = DateTime.now().millisecondsSinceEpoch - last;
    return elapsed > _promptCooldown.inMilliseconds;
  }

  Future<void> _markPromptShown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastPromptKey, DateTime.now().millisecondsSinceEpoch);
  }
}

final appPermissionsCoordinatorProvider = Provider<AppPermissionsCoordinator>((ref) {
  final coordinator = AppPermissionsCoordinator(ref);
  coordinator.start();
  ref.onDispose(coordinator.dispose);
  return coordinator;
});