import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../services/database/drift/drift_providers.dart';
import '../../../../services/sync/sync_providers.dart';
import '../../../../services/supabase/supabase_providers.dart';
import '../../../../shared/providers/app_data_invalidation.dart';
import '../../data/backup_service.dart';
import '../../data/cloud_backup_repository.dart';
import '../../data/support_import_repository.dart';
import '../../domain/backup_snapshot.dart';
import '../../domain/cloud_backup_entry.dart';

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    database: ref.watch(appDatabaseProvider),
    syncQueue: ref.watch(syncQueueRepositoryProvider),
  );
});

final cloudBackupRepositoryProvider = Provider<CloudBackupRepository>((ref) {
  return CloudBackupRepository(ref.watch(supabaseClientProvider));
});

final supportImportRepositoryProvider = Provider<SupportImportRepository>((ref) {
  return SupportImportRepository(ref.watch(supabaseClientProvider));
});

final backupPreviewProvider = FutureProvider<BackupSnapshot>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) throw StateError('Sem sessão');
  final session = ref.watch(sessionProvider).valueOrNull;
  return ref.watch(backupServiceProvider).buildSnapshot(
        userId: userId,
        userEmail: session?.user.email,
      );
});

final cloudBackupsProvider =
    FutureProvider<List<CloudBackupEntry>>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  try {
    return await ref.watch(cloudBackupRepositoryProvider).listBackups(userId);
  } on BackupException catch (e) {
    // Policies ainda não aplicadas: não quebra a tela de Backup.
    final msg = e.message.toLowerCase();
    if (msg.contains('não está disponível') ||
        msg.contains('sem permissão') ||
        msg.contains('policies')) {
      return const [];
    }
    rethrow;
  }
});

void invalidateDataAfterBackupRestore(WidgetRef ref) {
  invalidateAppDataCacheWidgetRef(ref);
}
