import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_mode_provider.dart';
import 'features/notifications/presentation/providers/notification_providers.dart';
import 'services/database/drift/drift_providers.dart';
import 'services/permissions/app_permissions_coordinator.dart';
import 'services/sync/sync_coordinator.dart';

class FacilitePlusApp extends ConsumerWidget {
  const FacilitePlusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    ref.watch(appDatabaseProvider);
    ref.watch(syncCoordinatorProvider);
    ref.watch(notificationCoordinatorProvider);
    ref.watch(notificationTapRouterProvider);
    ref.watch(appPermissionsCoordinatorProvider);

    return MaterialApp.router(
      title: 'Facilite Plus',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
