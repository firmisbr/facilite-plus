import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/router/routes.dart';
import '../../../../services/supabase/supabase_providers.dart';
import '../../../loans/presentation/providers/loans_providers.dart';
import '../../../payments/presentation/providers/payments_providers.dart';
import '../../../settings/presentation/providers/daily_loan_skip_sunday_provider.dart';
import '../../../update/domain/update_notification.dart';
import '../../../update/presentation/providers/update_providers.dart';
import '../../../../services/notifications/local_notification_service.dart';
import '../../../../services/notifications/installment_due_scanner.dart';
import '../../../../services/notifications/notification_prefs.dart';
import '../../../../services/notifications/update_background_work.dart';
import '../../notification_reschedule.dart';

final notificationPrefsProvider =
    FutureProvider<NotificationPrefs>((ref) => NotificationPrefs.load());

final notificationPreviewProvider =
    FutureProvider<DueInstallmentScanResult>((ref) async {
  ref.watch(dailyLoanSkipSundayProvider);
  final loans = await ref.watch(allLoansProvider.future);
  final payments = await ref.watch(allPaymentsForUserProvider.future);
  return InstallmentDueScanner.scan(loans: loans, payments: payments);
});

final notificationCoordinatorProvider = Provider<void>((ref) {
  ref.watch(dailyLoanSkipSundayProvider);

  ref.listen(sessionProvider, (previous, next) {
    if (next.valueOrNull != null) {
      LocalNotificationService.ensureInitialized().then((_) {
        rescheduleLoanNotificationsFromRef(ref);
        ref.invalidate(updateCheckProvider);
        unawaited(UpdateBackgroundWork.ensureScheduled());
      });
    }
  });

  ref.listen(allLoansProvider, (previous, next) {
    if (next.hasValue && ref.read(sessionProvider).valueOrNull != null) {
      rescheduleLoanNotificationsFromRef(ref);
    }
  });

  ref.listen(dailyLoanSkipSundayProvider, (previous, next) {
    if (previous == next) return;
    if (ref.read(sessionProvider).valueOrNull != null) {
      rescheduleLoanNotificationsFromRef(ref);
    }
  });

  ref.listen(updateCheckProvider, (previous, next) {
    next.whenData((result) {
      unawaited(UpdateNotification.maybeNotify(result));
    });
  });
});

/// Liga toque na notificação → rota do app (depois do [ProviderScope]).
final notificationTapRouterProvider = Provider<void>((ref) {
  final router = ref.watch(goRouterProvider);

  void openFromPayload(String? payload) {
    if (payload != UpdateNotification.payload) return;
    if (ref.read(sessionProvider).valueOrNull == null) return;
    router.push(AppRoutes.updates);
  }

  LocalNotificationService.onNotificationResponse = (response) {
    openFromPayload(response.payload);
  };

  unawaited(() async {
    final payload = await LocalNotificationService.consumeLaunchPayload();
    openFromPayload(payload);
  }());

  ref.onDispose(() {
    LocalNotificationService.onNotificationResponse = null;
  });
});
