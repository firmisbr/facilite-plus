import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/backup_snapshot.dart';
import '../domain/cloud_backup_entry.dart';

export '../domain/backup_snapshot.dart' show BackupException;

/// Snapshots pontuais no Storage privado `user-backups/{userId}/...`.
class CloudBackupRepository {
  CloudBackupRepository(this._supabase);

  final SupabaseClient _supabase;

  static const bucket = 'user-backups';
  static const maxKeptBackups = 5;

  String _folder(String userId) => userId;

  String _objectPath(String userId, String fileName) => '$userId/$fileName';

  Future<CloudBackupEntry> uploadSnapshot({
    required String userId,
    required BackupSnapshot snapshot,
  }) async {
    if (snapshot.userId != userId) {
      throw BackupException(
        'Backup inválido para esta conta. Faça login novamente.',
      );
    }
    snapshot.validateForSameAccountRestore(currentUserId: userId);

    final stamp = DateFormat('yyyy-MM-dd_HHmmss').format(DateTime.now().toUtc());
    final fileName = 'facilite-backup_$stamp.json';
    final path = _objectPath(userId, fileName);
    final bytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(snapshot.toJson())),
    );

    try {
      await _supabase.storage.from(bucket).uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'application/json',
              upsert: false,
            ),
          );
      await _pruneOldBackups(userId);
    } on StorageException catch (e) {
      throw BackupException(_friendlyStorageError(e));
    }

    return CloudBackupEntry(
      path: path,
      fileName: fileName,
      createdAt: DateTime.now().toUtc(),
      sizeBytes: bytes.length,
    );
  }

  Future<List<CloudBackupEntry>> listBackups(String userId) async {
    try {
      final objects = await _supabase.storage.from(bucket).list(
            path: _folder(userId),
            searchOptions: const SearchOptions(
              sortBy: SortBy(column: 'created_at', order: 'desc'),
            ),
          );

      final entries = <CloudBackupEntry>[];
      for (final obj in objects) {
        final name = obj.name;
        if (name.isEmpty || !name.endsWith('.json')) continue;
        final created = DateTime.tryParse(obj.createdAt ?? '') ??
            DateTime.tryParse(obj.updatedAt ?? '') ??
            _parseStampFromFileName(name) ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
        entries.add(
          CloudBackupEntry(
            path: _objectPath(userId, name),
            fileName: name,
            createdAt: created.toUtc(),
            sizeBytes: obj.metadata?['size'] is int
                ? obj.metadata!['size'] as int
                : int.tryParse('${obj.metadata?['size'] ?? ''}'),
          ),
        );
      }

      entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return entries;
    } on StorageException catch (e) {
      throw BackupException(_friendlyStorageError(e));
    }
  }

  Future<BackupSnapshot> downloadSnapshot({
    required String userId,
    required String path,
  }) async {
    if (!path.startsWith('$userId/')) {
      throw BackupException('Backup não pertence a esta conta.');
    }

    try {
      final bytes = await _supabase.storage.from(bucket).download(path);
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        throw BackupException('Backup na nuvem inválido.');
      }
      final snapshot = BackupSnapshot.fromJson(decoded);
      snapshot.validateForSameAccountRestore(currentUserId: userId);
      return snapshot;
    } on BackupException {
      rethrow;
    } on StorageException catch (e) {
      throw BackupException(_friendlyStorageError(e));
    } on FormatException {
      throw BackupException('Backup na nuvem corrompido.');
    }
  }

  Future<void> deleteBackup({
    required String userId,
    required String path,
  }) async {
    if (!path.startsWith('$userId/')) {
      throw BackupException('Backup não pertence a esta conta.');
    }
    try {
      await _supabase.storage.from(bucket).remove([path]);
    } on StorageException catch (e) {
      throw BackupException(_friendlyStorageError(e));
    }
  }

  Future<void> _pruneOldBackups(String userId) async {
    final entries = await listBackups(userId);
    if (entries.length <= maxKeptBackups) return;
    final toRemove = entries.skip(maxKeptBackups).map((e) => e.path).toList();
    if (toRemove.isEmpty) return;
    await _supabase.storage.from(bucket).remove(toRemove);
  }

  DateTime? _parseStampFromFileName(String name) {
    final match = RegExp(
      r'facilite-backup_(\d{4}-\d{2}-\d{2})_(\d{6})\.json$',
    ).firstMatch(name);
    if (match == null) return null;
    final date = match.group(1)!;
    final time = match.group(2)!;
    final hh = time.substring(0, 2);
    final mm = time.substring(2, 4);
    final ss = time.substring(4, 6);
    return DateTime.tryParse('${date}T$hh:$mm:$ss.000Z');
  }

  String _friendlyStorageError(StorageException e) {
    final status = e.statusCode;
    final raw = e.message.toLowerCase();
    if (status == '404' ||
        status == '400' ||
        raw.contains('bucket') ||
        raw.contains('not found')) {
      return 'Backup na nuvem ainda não está disponível neste projeto.';
    }
    if (status == '403' ||
        raw.contains('row-level security') ||
        raw.contains('policy') ||
        raw.contains('unauthorized') ||
        raw.contains('permission')) {
      return 'Sem permissão no backup na nuvem. Confirme as policies RLS do bucket user-backups.';
    }
    final msg = e.message.trim();
    if (msg.isEmpty) return 'Falha no backup na nuvem.';
    return msg;
  }
}
