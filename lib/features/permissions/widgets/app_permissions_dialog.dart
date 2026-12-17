import 'package:flutter/material.dart';

import '../../../services/permissions/app_permissions_service.dart';

/// Explica e dispara o pedido de permissões ao usuário.
Future<bool?> showAppPermissionsDialog(
  BuildContext context,
  AppPermissionsSnapshot snapshot, {
  bool firstLaunch = false,
}) {
  final missing = snapshot.missingLabels;

  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('Permissões em tempo real'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Para lembretes de cobrança, aviso de atualização e '
              'checagens com o app fechado, o Android precisa destas '
              'autorizações:',
            ),
            if (missing.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final line in missing)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• '),
                      Expanded(child: Text(line)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        if (!firstLaunch)
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Depois'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(firstLaunch ? 'Continuar' : 'Conceder agora'),
        ),
      ],
    ),
  );
}