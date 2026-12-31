import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_selfcare/core/database/app_database.dart';

import '../support/app_harness.dart';
import '../support/layout_probe.dart';
import 'pantalla_minima_test.dart' show rutasMinimas;

/// Con las letras de verdad (las de prueba son mucho más anchas), ninguna palabra se corta
/// por la mitad en una pantalla de 320 px con la letra del teléfono en 1,3.
void main() {
  setUpAll(() async {
    final Object? manifiesto = jsonDecode(await rootBundle.loadString('FontManifest.json'));
    for (final Map<String, Object?> f
        in (manifiesto! as List<Object?>).cast<Map<String, Object?>>()) {
      final FontLoader familia = FontLoader(f['family']! as String);
      for (final Map<String, Object?> a
          in (f['fonts']! as List<Object?>).cast<Map<String, Object?>>()) {
        familia.addFont(rootBundle.load(a['asset']! as String));
      }
      await familia.load();
    }
  });

  for (final String idioma in <String>['es', 'en', 'pt']) {
    for (final String ruta in rutasMinimas) {
      testWidgets('$idioma $ruta', (WidgetTester tester) async {
        final AppDatabase db = harnessDatabase();
        await tester.runAsync(() => seedHarness(db, SeedProfile.typical, 'salvia_lino'));
        await pumpHarness(
          tester,
          db: db,
          themeKey: 'salvia_lino',
          route: ruta,
          size: const Size(320, 568),
          textScale: 1.3,
          idioma: idioma,
        );
        final Set<String> partidas = palabrasPartidas(tester);
        final Finder lista = find.byType(Scrollable);
        for (int i = 0; i < 24 && lista.evaluate().isNotEmpty; i++) {
          await tester.drag(lista.first, const Offset(0, -300), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 120));
          partidas.addAll(palabrasPartidas(tester));
        }
        expect(partidas, isEmpty);
        expect(tester.takeException(), isNull);
        await unmountHarness(tester, db);
      });
    }
  }
}
