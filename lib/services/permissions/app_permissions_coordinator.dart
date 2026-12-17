import 'dart:async' show unawaited;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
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
const _firstLaunchKey = 'app_permissions_requested_on_first_launch';
const _promptCooldown = Duration(hours: 12);

/// Pede permissões na primeira abertura e, depois, se algo ainda faltar.
class AppPermissionsCoordinator with WidgetsBindingObserver {
  AppPermissionsCoordinator(this._ref);

  final Ref _ref;
  bool _busy = false;
  bool _hadSession = false;

  /// Diálogos de permissão do sistema (notificações, bateria, OTA) só no mobile.
  static bool get _promptsSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  void start() {
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_promptsSupported) {
        unawaited(_afterPermissionsReady());
        return;
      }
      unawaited(_requestOnFirstLaunch());
    });

    _ref.listen(sessionProvider, (previous, next) {
      final isLoggedIn = next.valueOrNull != null;
      final wasLoggedIn = previous?.valueOrNull != null;
      _hadSession = isLoggedIn;
      if (!isLoggedIn) return;
      if (!wasLoggedIn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_promptsSupported) {
            unawaited(_afterPermissionsReady());
            return;
          }
          unawaited(_ensureRealtimePermissions(promptIfMissing: true));
        });
      }
    });

    _hadSession = _ref.read(sessionProvider).valueOrNull != null;
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!_promptsSupported) return;
    if (!_hadSession || _ref.read(sessionProvider).valueOrNull == null) return;
    unawaited(_ensureRealtimePermissions(promptIfMissing: false));
  }

  /// Primeira abertura após instalar: explica e dispara os diálogos do sistema.
  Future<void> _requestOnFirstLaunch() async {
    if (!_promptsSupported) {
      await _afterPermissionsReady();
      return;
    }
    if (_busy) return;
    _busy = true;
    var alreadyRequested = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      alreadyRequested = prefs.getBool(_firstLaunchKey) == true;
      if (!alreadyRequested) {
        final ctx = await _waitForContext();
        if (ctx == null || !ctx.mounted) {
          await AppPermissionsService.requestAll();
        } else {
          final snapshot = await AppPermissionsService.evaluate();
          if (!ctx.mounted) {
            await AppPermissionsService.requestAll();
          } else if (!snapshot.allReady) {
            await showAppPermissionsDialog(ctx, snapshot, firstLaunch: true);
            await AppPermissionsService.requestAll();
          }
        }
        await prefs.setBool(_firstLaunchKey, true);
        await _markPromptShown();
      }
      await _afterPermissionsReady();
    } finally {
      _busy = false;
    }

    if (alreadyRequested && _ref.read(sessionProvider).valueOrNull != null) {
      await _ensureRealtimePermissions(promptIfMissing: true);
    }
  }

  Future<BuildContext?> _waitForContext() async {
    for (var attempt = 0; attempt < 10; attempt++) {
      final ctx = _ref
          .read(goRouterProvider)
          .routerDelegate
          .navigatorKey
          .currentContext;
      if (ctx != null && ctx.mounted) return ctx;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return null;
  }

  Future<void> _ensureRealtimePermissions({required bool promptIfMissing}) async {
    if (!_promptsSupported) {
      await _afterPermissionsReady();
      return;
    }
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