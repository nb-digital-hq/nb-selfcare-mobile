import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../shared/theme/sc_colors.dart';
import '../../../../../shared/theme/sc_tokens.dart';
import '../../../../../shared/widgets/app_icons.dart';
import '../../../../../shared/widgets/sheet.dart';
import '../../../../widgets/widgets_inicio.dart';

/// Fila de Ajustes que ofrece poner los widgets en la pantalla de inicio.
class WidgetsTile extends ConsumerWidget {
  const WidgetsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScColors c = context.sc;
    final AppLocalizations l = context.l10n;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.widgets_outlined, size: 22, color: c.text2),
      title: Text(l.widgetsTitulo),
      subtitle: Text(l.widgetsNota),
      trailing: Icon(AppIcons.chevronRight, color: c.text3),
      onTap: () => unawaited(_abrir(context, ref)),
    );
  }
}

Future<void> _abrir(BuildContext context, WidgetRef ref) async {
  final AppLocalizations l = context.l10n;
  final WidgetDeInicio? cual = await mostrarHojaMenu<WidgetDeInicio>(
    context,
    builder: (BuildContext ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(ScSpace.gutter, 0, ScSpace.gutter, ScSpace.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l.widgetsTitulo, style: ctx.text.titleMedium),
          const SizedBox(height: ScSpace.s),
          for (final (WidgetDeInicio w, IconData icono, String titulo, String nota)
              in <(WidgetDeInicio, IconData, String, String)>[
                (WidgetDeInicio.agua, Icons.water_drop_outlined, l.widgetAgua, l.widgetAguaNota),
                (WidgetDeInicio.ayuno, Icons.timer_outlined, l.widgetAyuno, l.widgetAyunoNota),
                (WidgetDeInicio.tomas, Icons.medication_outlined, l.widgetTomas, l.widgetTomasNota),
              ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icono),
              title: Text(titulo),
              subtitle: Text(nota),
              trailing: const Icon(AppIcons.add),
              onTap: () => Navigator.of(ctx).pop(w),
            ),
        ],
      ),
    ),
  );
  if (cual == null) return;
  if (await ref.read(widgetsDeInicioProvider).fijar(cual) || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l.widgetsAMano)));
}
