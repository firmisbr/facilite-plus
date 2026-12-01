class CloudBackupEntry {
  const CloudBackupEntry({
    required this.path,
    required this.fileName,
    required this.createdAt,
    this.sizeBytes,
  });

  /// Caminho completo no bucket (ex.: `{userId}/facilite-backup_....json`).
  final String path;
  final String fileName;
  final DateTime createdAt;
  final int? sizeBytes;

  String get displayLabel {
    final local = createdAt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $hh:$mm';
  }
}
