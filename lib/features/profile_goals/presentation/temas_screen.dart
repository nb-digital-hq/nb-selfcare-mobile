import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/platform/plataforma.dart';
import '../../../shared/theme/sc_colors.dart';
import '../../../shared/theme/sc_estilo.dart';
import '../../../shared/theme/sc_theme.dart';
import '../../../shared/theme/sc_tokens.dart';
import '../../../shared/theme/theme_controller.dart';
import '../../../shared/theme/theme_l10n.dart';
import '../../../shared/widgets/auto_fit_text.dart';
import '../../../shared/widgets/chip_pill.dart';
import '../../../shared/widgets/sub_header.dart';

/// Grupo propio de esta app en el catálogo de la suite.
const String kGrupoPropio = 'nb_selfcare';

/// Orden canónico de las apps de la suite (TEMAS_SUITE.md §3.5).
const List<String> kOrdenSuite = <String>[
  'nb_hub',
  'nb_books',
  'nb_selfcare',
  'nb_sound',
  'nb_capital',
  'nb_vault',
  'nb_memory',
];

/// Nombre visible de cada grupo: las apps siempre con su prefijo `NB`.
String nombreGrupo(AppLocalizations l10n, String grupo) => switch (grupo) {
  'nb_hub' => 'NB Hub',
  'nb_books' => 'NB Books',
  'nb_selfcare' => 'NB SelfCare',
  'nb_sound' => 'NB Sound',
  'nb_capital' => 'NB Capital',
  'nb_vault' => 'NB Vault',
  'nb_memory' => 'NB Memory',
  _ => l10n.temasPersonales,
};

/// Los cien temas en el orden obligatorio: los diez propios, las otras seis
/// apps en orden canónico y, al final, los treinta estilos personales.
List<ScThemeDef> temasOrdenados() {
  int rango(ScThemeDef d) {
    final String g = d.grupo ?? 'personal';
    if (g == kGrupoPropio) return 0;
    if (g == 'personal') return 99;
    return kOrdenSuite.indexOf(g) + 1;
  }

  final List<ScThemeDef> lista = List<ScThemeDef>.of(kScThemes);
  // `List.sort` no es estable: se desempata por la posición original.
  final Map<String, int> posicion = <String, int>{
    for (int i = 0; i < lista.length; i++) lista[i].key: i,
  };
  lista.sort((ScThemeDef a, ScThemeDef b) {
    final int r = rango(a).compareTo(rango(b));
    return r != 0 ? r : posicion[a.key]!.compareTo(posicion[b.key]!);
  });
  return lista;
}

/// Catálogo de temas en dos columnas con filtros por grupo. Tocar aplica y
/// guarda al instante: no hay botón Guardar.
class TemasScreen extends ConsumerStatefulWidget {
  const TemasScreen({super.key});

  @override
  ConsumerState<TemasScreen> createState() => _TemasScreenState();
}

class _TemasScreenState extends ConsumerState<TemasScreen> {
  String _filtro = kGrupoPropio;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final AppLocalizations l10n = context.l10n;
    final String activo = migrarTema(ref.watch(themeControllerProvider));
    final List<ScThemeDef> todos = temasOrdenados();
    final List<String> grupos = <String>[
      kGrupoPropio,
      for (final String g in kOrdenSuite)
        if (g != kGrupoPropio) g,
      'personal',
    ];
    final List<ScThemeDef> visibles = _filtro == 'todos'
        ? todos
        : todos.where((ScThemeDef d) => (d.grupo ?? 'personal') == _filtro).toList();

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SubHeader(title: l10n.temasTitle),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: ScSpace.gutter),
                children: <Widget>[
                  for (final String g in grupos) ...<Widget>[
                    ChipPill(
                      label: nombreGrupo(l10n, g),
                      active: _filtro == g,
                      onTap: () => setState(() => _filtro = g),
                    ),
                    const SizedBox(width: ScSpace.s),
                  ],
                  ChipPill(
                    label: l10n.temasTodos(todos.length.toString()),
                    active: _filtro == 'todos',
                    onTap: () => setState(() => _filtro = 'todos'),
                  ),
                  // Fuera del catálogo: el acento del fondo de pantalla (Android 12+).
                  if (funcionesAndroid) ...<Widget>[
                    const SizedBox(width: ScSpace.s),
                    ChipPill(
                      label: l10n.settingsDynamicTheme,
                      active: ref.watch(themeControllerProvider) == kDynamicThemeKey,
                      onTap: () {
                        unawaited(HapticFeedback.selectionClick());
                        unawaited(
                          ref.read(themeControllerProvider.notifier).selectTheme(kDynamicThemeKey),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(
                  ScSpace.gutter,
                  ScSpace.xs,
                  ScSpace.gutter,
                  ScSpace.xxl,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 48,
                ),
                itemCount: visibles.length,
                itemBuilder: (BuildContext context, int i) {
                  final ScThemeDef d = visibles[i];
                  return _Tema(
                    def: d,
                    activo: d.key == activo,
                    onTap: () {
                      unawaited(HapticFeedback.selectionClick());
                      unawaited(ref.read(themeControllerProvider.notifier).selectTheme(d.key));
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tema extends StatelessWidget {
  const _Tema({required this.def, required this.activo, required this.onTap});

  final ScThemeDef def;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final String nombre = themeName(context.l10n, def);
    final BorderSide borde = activo
        ? BorderSide(color: c.isFlat ? c.text : c.accent, width: 1.5)
        : (c.isFlat ? BorderSide(color: c.line2, width: 1.2) : BorderSide.none);
    return Semantics(
      selected: activo,
      button: true,
      label: nombre,
      excludeSemantics: true,
      child: Material(
        color: activo && !c.isFlat ? c.soft : c.bg2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.estilo.radioFila),
          side: borde,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ScSpace.m, vertical: 5),
            child: Row(
              children: <Widget>[
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: def.colors.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: def.colors.bg, width: 2),
                  ),
                ),
                const SizedBox(width: ScSpace.s),
                Expanded(
                  child: AutoFitText(
                    nombre,
                    maxLines: 2,
                    minFontSize: 11,
                    style: TextStyle(
                      fontFamily: ScFonts.ui,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
