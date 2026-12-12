import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_selfcare/shared/theme/sc_colors.dart';
import 'package:nb_selfcare/shared/theme/sc_theme.dart';

/// Contraste WCAG 2.1 entre dos colores opacos.
double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('Catálogo de temas', () {
    test('trae los cien temas de la suite con NB SelfCare primero y migra los anteriores', () {
      expect(kScThemes, hasLength(100));
      expect(kScThemes.map((ScThemeDef d) => d.key).toSet(), hasLength(100));
      expect(kScThemes.take(10).every((ScThemeDef d) => d.grupo == 'nb_selfcare'), isTrue);
      expect(kScThemes.skip(70).every((ScThemeDef d) => d.grupo == 'personal'), isTrue);
      expect(scThemeByKey('samsung_dark').key, 'selfcare_pulso_nocturno');
      expect(scThemeByKey('samsung_light').key, 'selfcare_lino_carmesi');
      expect(scThemeByKey('nxtpaper_sepia').colors.isFlat, isTrue);
    });

    test('todos los temas cumplen contraste AA en texto, botones y acentos', () {
      for (final ScThemeDef def in kScThemes) {
        final ScColors c = def.colors;
        String why(String what, double ratio) => '${def.key}: $what = ${ratio.toStringAsFixed(2)}';
        for (final Color surface in <Color>[c.bg, c.bg2]) {
          final double text = _contrast(c.text, surface);
          final double text2 = _contrast(c.text2, surface);
          final double text3 = _contrast(c.text3, surface);
          final double accent = _contrast(c.accent, surface);
          // TEMAS_SUITE.md §3: `texto` (text) >= 7:1, `textoSec` (text2) >= 4.5:1 y
          // `acento` (accent) >= 4.5:1 sobre `fondo` (bg) y `fondoElevado` (bg2).
          expect(text, greaterThanOrEqualTo(7), reason: why('text', text));
          expect(text2, greaterThanOrEqualTo(4.5), reason: why('text2', text2));
          expect(accent, greaterThanOrEqualTo(4.5), reason: why('accent', accent));
          // `text3` es `textoMuted`, que la norma no regula: se reserva a metadatos
          // y se le exige el mínimo AA de texto grande.
          expect(text3, greaterThanOrEqualTo(3), reason: why('text3', text3));
        }
        final double onBg3 = _contrast(c.text2, c.bg3);
        final double ink = _contrast(c.ink, c.accent);
        expect(onBg3, greaterThanOrEqualTo(4.5), reason: why('text2/bg3', onBg3));
        expect(ink, greaterThanOrEqualTo(4.5), reason: why('ink/accent', ink));
      }
    });

    test('en tinta (papel claro, oscuro y sepia) los macros se distinguen por intensidad', () {
      for (final String key in <String>['personal_eink_alto_claro', 'personal_eink_alto_oscuro']) {
        final ScColors c = scThemeByKey(key).colors;
        expect(c.protein, isNot(equals(c.carbs)), reason: key);
        expect(c.carbs, isNot(equals(c.fat)), reason: key);
        // La tinta diluida conserva el tono del papel (sepia sigue siendo cálida).
        expect(_contrast(c.carbs, c.bg), greaterThan(_contrast(c.fat, c.bg)), reason: key);
      }
    });

    test('Modo Papel: sin ondas de toque ni transiciones de página animadas', () {
      for (final ScThemeDef def in kScThemes.where((ScThemeDef d) => d.colors.isFlat)) {
        final ThemeData theme = ScTheme.build(def.key);
        expect(theme.splashFactory, same(NoSplash.splashFactory), reason: def.key);
        final PageTransitionsBuilder builder =
            theme.pageTransitionsTheme.builders[TargetPlatform.android]!;
        expect(builder, isNot(isA<FadeForwardsPageTransitionsBuilder>()), reason: def.key);
        expect(theme.cardTheme.elevation, 0, reason: def.key);
      }
      final ThemeData color = ScTheme.build('selfcare_pulso_nocturno');
      expect(
        color.pageTransitionsTheme.builders[TargetPlatform.android],
        isA<FadeForwardsPageTransitionsBuilder>(),
      );
    });

    test('FilledButton.tonal usa el contenedor tonal del tema, no el acento sólido', () {
      final ThemeData theme = ScTheme.build('selfcare_pulso_nocturno');
      final ScColors c = scThemeByKey('selfcare_pulso_nocturno').colors;
      expect(theme.filledButtonTheme.style?.backgroundColor?.resolve(<WidgetState>{}), isNull);
      expect(theme.colorScheme.secondaryContainer, isNot(equals(c.accent)));
      expect(theme.colorScheme.primary, c.accent);
    });
  });
}
