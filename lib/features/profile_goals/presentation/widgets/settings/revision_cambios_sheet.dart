import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/sync/campos_sincronizacion.dart';
import '../../../../../shared/theme/sc_colors.dart';
import '../../../../../shared/theme/sc_estilo.dart';
import '../../../../../shared/theme/sc_theme.dart';
import '../../../application/enlace_pc.dart';

typedef _EnRevision = ({String registro, String entidad, Map<String, Object?>? datos});

/// Abre la hoja con los cambios en revisión: cada registro en una tarjeta, con
/// nombres de campo traducidos y valores ya formateados.
Future<void> mostrarRevisionDeCambios(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const _RevisionDeCambios(),
);

class _RevisionDeCambios extends ConsumerStatefulWidget {
  const _RevisionDeCambios();

  @override
  ConsumerState<_RevisionDeCambios> createState() => _RevisionDeCambiosState();
}

class _RevisionDeCambiosState extends ConsumerState<_RevisionDeCambios> {
  late Future<List<_EnRevision>> _lista = ref.read(enlacePcProvider.notifier).enRevision();
  String? _ocupado;

  Future<void> _usarEquipo(String registro) async {
    setState(() => _ocupado = registro);
    try {
      await ref.read(enlacePcProvider.notifier).usarLaDelEquipo(registro);
    } finally {
      if (mounted) {
        setState(() {
          _ocupado = null;
          _lista = ref.read(enlacePcProvider.notifier).enRevision();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final String idioma = Localizations.localeOf(context).languageCode;
    final TextStyle ayuda = TextStyle(
      fontFamily: ScFonts.ui,
      fontSize: 12,
      color: c.text2,
      height: 1.35,
    );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (BuildContext context, ScrollController desplazamiento) =>
          FutureBuilder<List<_EnRevision>>(
            future: _lista,
            builder: (BuildContext context, AsyncSnapshot<List<_EnRevision>> s) {
              final List<_EnRevision> lista = s.data ?? const <_EnRevision>[];
              return ListView(
                controller: desplazamiento,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                children: <Widget>[
                  Text(
                    context.l10n.pcRevisarTitulo,
                    style: TextStyle(
                      fontFamily: ScFonts.display,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(context.l10n.pcRevisarAyuda, style: ayuda),
                  const SizedBox(height: 4),
                  Text(context.l10n.pcConservarAyuda, style: ayuda),
                  const SizedBox(height: 16),
                  if (s.connectionState != ConnectionState.done)
                    const Center(child: CircularProgressIndicator())
                  else if (lista.isEmpty)
                    Text(context.l10n.pcRevisarVacio, style: ayuda)
                  else
                    for (final _EnRevision r in lista)
                      _Tarjeta(
                        cambio: r,
                        idioma: idioma,
                        ocupado: _ocupado != null,
                        onUsarEquipo: () => unawaited(_usarEquipo(r.registro)),
                      ),
                ],
              );
            },
          ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.cambio,
    required this.idioma,
    required this.ocupado,
    required this.onUsarEquipo,
  });

  final _EnRevision cambio;
  final String idioma;
  final bool ocupado;
  final VoidCallback onUsarEquipo;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final Map<String, Object?>? datos = cambio.datos;
    final List<MapEntry<String, Object?>> campos = datos == null
        ? const <MapEntry<String, Object?>>[]
        : datos.entries.where((MapEntry<String, Object?> e) => !esCampoTecnico(e.key)).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.bg2,
        borderRadius: BorderRadius.circular(context.estilo.radio(16)),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            rotuloDeEntidad(cambio.entidad, idioma),
            style: TextStyle(
              fontFamily: ScFonts.display,
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: c.text,
            ),
          ),
          const SizedBox(height: 8),
          if (datos == null)
            Text(
              context.l10n.pcRevisarBorrado,
              style: TextStyle(fontFamily: ScFonts.ui, fontSize: 13, color: c.text2),
            ),
          for (final MapEntry<String, Object?> e in campos)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      rotuloDeCampo(e.key, idioma),
                      style: TextStyle(fontFamily: ScFonts.ui, fontSize: 13, color: c.text2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      valorDeCampo(e.key, e.value, idioma),
                      textAlign: TextAlign.end,
                      softWrap: true,
                      style: TextStyle(
                        fontFamily: ScFonts.ui,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonal(
              onPressed: ocupado ? null : onUsarEquipo,
              child: Text(context.l10n.pcUsarEquipo),
            ),
          ),
        ],
      ),
    );
  }
}
