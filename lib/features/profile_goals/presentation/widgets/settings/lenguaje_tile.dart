import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../shared/theme/sc_colors.dart';
import '../../../../../shared/theme/sc_estilo.dart';
import '../../../../../shared/theme/sc_tokens.dart';
import '../../../../../shared/theme/theme_controller.dart';
import '../../../../../shared/widgets/app_icons.dart';
import '../../../../../shared/widgets/sheet.dart';

/// Nombre visible de cada lenguaje, igual que en el escritorio.
String nombreLenguaje(AppLocalizations l10n, ScLenguaje l) => switch (l) {
  ScLenguaje.tonal => l10n.lenguajeTonal,
  ScLenguaje.suave => l10n.lenguajeSuave,
  ScLenguaje.nitido => l10n.lenguajeNitido,
};

String _nota(AppLocalizations l10n, ScLenguaje l) => switch (l) {
  ScLenguaje.tonal => l10n.lenguajeTonalNota,
  ScLenguaje.suave => l10n.lenguajeSuaveNota,
  ScLenguaje.nitido => l10n.lenguajeNitidoNota,
};

/// Fila de Ajustes que cambia la forma de la app sin tocar los colores del
/// tema. Se aplica y se guarda al elegir.
class LenguajeTile extends ConsumerWidget {
  const LenguajeTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScColors c = context.sc;
    final AppLocalizations l10n = context.l10n;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.category_outlined, size: 22, color: c.text2),
      title: Text(l10n.lenguajeTitulo),
      subtitle: Text(nombreLenguaje(l10n, ref.watch(lenguajeControllerProvider))),
      trailing: Icon(AppIcons.chevronRight, color: c.text3),
      onTap: () => unawaited(_elegir(context, ref)),
    );
  }
}

Future<void> _elegir(BuildContext context, WidgetRef ref) async {
  final AppLocalizations l10n = context.l10n;
  final ScLenguaje actual = ref.read(lenguajeControllerProvider);
  final ScLenguaje? elegido = await mostrarHojaMenu<ScLenguaje>(
    context,
    builder: (BuildContext ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(ScSpace.gutter, 0, ScSpace.gutter, ScSpace.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: ScSpace.s),
            child: Text(l10n.lenguajeTitulo, style: ctx.text.titleMedium),
          ),
          RadioGroup<ScLenguaje>(
            groupValue: actual,
            onChanged: (ScLenguaje? v) => Navigator.of(ctx).pop(v),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final ScLenguaje l in ScLenguaje.values)
                  RadioListTile<ScLenguaje>(
                    contentPadding: EdgeInsets.zero,
                    value: l,
                    title: Text(nombreLenguaje(l10n, l)),
                    subtitle: Text(_nota(l10n, l)),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  if (elegido == null || elegido == actual) return;
  await ref.read(lenguajeControllerProvider.notifier).elegir(elegido);
}
