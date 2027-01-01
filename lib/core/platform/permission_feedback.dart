import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'system_permissions.dart';

/// Texto que explica qué deja de funcionar cuando se niega [permission].
String permissionDeniedMessage(AppLocalizations l10n, AppPermission permission) =>
    switch (permission) {
      AppPermission.camera => l10n.permissionDeniedCamera,
      AppPermission.notifications => l10n.permissionDeniedNotifications,
      AppPermission.exactAlarms => l10n.permissionDeniedExactAlarms,
      AppPermission.microphone => l10n.permissionDeniedMicrophone,
    };

/// Pide [permission] y, si el sistema lo niega (o ya estaba negado para
/// siempre y no muestra diálogo), lo dice con un aviso que abre los ajustes
/// de la app. Nada se da por negado en silencio.
Future<bool> requestPermissionWithFeedback(
  BuildContext context,
  SystemPermissions permissions,
  AppPermission permission,
) async {
  final bool granted = await permissions.request(permission);
  if (granted || !context.mounted) return granted;
  final AppLocalizations l10n = context.l10n;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(permissionDeniedMessage(l10n, permission)),
        duration: const Duration(seconds: 8),
        // Con acción, Flutter lo dejaría fijo hasta deslizarlo: se va solo.
        persist: false,
        action: SnackBarAction(
          label: l10n.permissionOpenSettings,
          onPressed: () => permissions.openAppSettings(),
        ),
      ),
    );
  return false;
}
