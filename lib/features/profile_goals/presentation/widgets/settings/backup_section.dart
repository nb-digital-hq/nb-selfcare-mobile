import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/services/backup_service.dart';
import '../../../../../core/services/suite_service.dart';
import '../../../../../shared/theme/sc_colors.dart';
import '../../../../../shared/theme/sc_theme.dart';
import '../../../../../shared/utils/date_formats.dart';
import '../../../../../shared/widgets/app_icons.dart';
import '../../../../../shared/widgets/health_card.dart';
import '../../../../../shared/widgets/section_head.dart';

/// Una copia que ya está en el teléfono y se puede recuperar.
typedef CopiaEnElTelefono = ({File archivo, DateTime fecha, bool antesDeRestaurar});

/// Las copias que la app hace sola y, si se restauró alguna vez, lo que había antes.
final copiasEnElTelefonoProvider = FutureProvider.autoDispose<List<CopiaEnElTelefono>>((
  Ref ref,
) async {
  final File? antes = await ref.watch(backupServiceProvider).estadoAnterior();
  return <CopiaEnElTelefono>[
    if (antes != null) (archivo: antes, fecha: antes.lastModifiedSync(), antesDeRestaurar: true),
    for (final c in await ref.watch(suiteServiceProvider).guardadas())
      (archivo: c.archivo, fecha: c.fecha, antesDeRestaurar: false),
  ];
});

/// Copia de seguridad y restauración.
class BackupSection extends ConsumerWidget {
  const BackupSection({super.key, required this.onRestore, required this.onRestoreSaved});

  final VoidCallback onRestore;
  final ValueChanged<CopiaEnElTelefono> onRestoreSaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScColors c = context.sc;
    final List<CopiaEnElTelefono> copias =
        ref.watch(copiasEnElTelefonoProvider).value ?? const <CopiaEnElTelefono>[];
    final String idioma = context.l10n.localeName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHead(
          title: context.l10n.settingsPortabilidadYRespaldoLocal,
          subtitle: context.l10n.settingsTusDatosSon100Tuyos,
          padding: const EdgeInsets.symmetric(vertical: 4),
        ),
        const SizedBox(height: 8),
        HealthCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                context.l10n.settingsCopiaAtomicaSqliteVacuumInto,
                style: TextStyle(
                  fontFamily: ScFonts.display,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: c.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.settingsGeneraUnaCopiaIntegraY,
                style: TextStyle(
                  fontFamily: ScFonts.ui,
                  fontSize: 12,
                  color: c.text2,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.file_download_outlined, size: 19),
                  label: Text(
                    context.l10n.settingsExportarYCompartirSqlite,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () async {
                    unawaited(HapticFeedback.selectionClick());
                    await ref
                        .read(backupServiceProvider)
                        .shareDatabaseBackup(subject: context.l10n.backupShareSubject);
                  },
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  icon: const Icon(AppIcons.restore, size: 18),
                  label: Text(
                    context.l10n.settingsRestaurarRespaldoSqlite,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: onRestore,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                context.l10n.backupAutoTitle,
                style: TextStyle(
                  fontFamily: ScFonts.display,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: c.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                copias.every((CopiaEnElTelefono e) => e.antesDeRestaurar)
                    ? context.l10n.backupAutoNone
                    : context.l10n.backupAutoHint(SuiteService.conservar),
                style: TextStyle(
                  fontFamily: ScFonts.ui,
                  fontSize: 12,
                  color: c.text2,
                  height: 1.35,
                ),
              ),
              for (final CopiaEnElTelefono e in copias)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    e.antesDeRestaurar ? Icons.undo_rounded : Icons.history_rounded,
                    size: 21,
                    color: c.text2,
                  ),
                  title: Text(
                    '${DateFormats.shortDate(e.fecha, idioma)} · ${DateFormats.time(e.fecha, idioma)}',
                  ),
                  subtitle: Text(
                    e.antesDeRestaurar
                        ? context.l10n.backupBeforeRestore
                        : context.l10n.backupTapToRestore,
                  ),
                  trailing: Icon(AppIcons.chevronRight, color: c.text3),
                  onTap: () => onRestoreSaved(e),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
