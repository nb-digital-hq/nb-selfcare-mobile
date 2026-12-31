import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_selfcare/core/database/app_database.dart';

import '../support/app_harness.dart';
import '../support/layout_probe.dart';

/// El peor caso habitual: teléfono de 320 px con la letra del sistema ampliada, en los
/// tres idiomas. Ninguna fila ni columna puede desbordar.
const List<String> rutasMinimas = <String>[
  '/hoy',
  '/comer',
  '/cuerpo',
  '/cuidado',
  '/nibi',
  '/perfil',
  '/ayuno',
  '/protocolo',
  '/libre',
  '/compra',
  '/rutinas',
  '/privacidad',
  '/ajustes',
  '/ajustes/temas',
  '/ajustes/icono',
  '/ajustes/hub',
  '/ajustes/acerca',
];

void main() {
  for (final String idioma in <String>['es', 'en', 'pt']) {
    for (final double letra in <double>[1.3, 2]) {
      for (final String ruta in rutasMinimas) {
        testWidgets('320 px ×$letra $idioma $ruta', (WidgetTester tester) async {
          final AppDatabase db = harnessDatabase();
          await tester.runAsync(() => seedHarness(db, SeedProfile.typical, 'salvia_lino'));
          await pumpHarness(
            tester,
            db: db,
            themeKey: 'salvia_lino',
            route: ruta,
            size: const Size(320, 568),
            textScale: letra,
            idioma: idioma,
          );
          String desbordes = describeOverflows(tester);
          final Finder lista = find.byType(Scrollable);
          if (lista.evaluate().isNotEmpty) {
            for (int i = 0; i < 24; i++) {
              await tester.drag(lista.first, const Offset(0, -300), warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 120));
              desbordes += describeOverflows(tester);
            }
          }
          final Object? error = tester.takeException();
          expect(error, isNull, reason: '$idioma $ruta ×$letra\n$desbordes');
          await unmountHarness(tester, db);
        });
      }
    }
  }
}
