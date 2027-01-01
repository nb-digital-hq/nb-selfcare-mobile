import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/shared/theme/sc_theme.dart';

import '../support/app_harness.dart';

double _contraste(Color a, Color b) {
  final double x = a.computeLuminance() + 0.05;
  final double y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('«Deshacer» se lee sobre el aviso con cualquier color', () {
    const Color claro = Color(0xFFF5F1E8);
    const Color oscuro = Color(0xFF15130F);
    for (final Color acento in Colors.primaries) {
      for (final (Color fondo, Color hacia) in <(Color, Color)>[(oscuro, claro), (claro, oscuro)]) {
        expect(
          _contraste(colorLegible(acento, fondo: fondo, hacia: hacia), fondo),
          greaterThanOrEqualTo(7),
        );
      }
    }
  });

  testWidgets('un enlace cierra la hoja abierta antes de cambiar de pantalla', (
    WidgetTester tester,
  ) async {
    final AppDatabase db = harnessDatabase();
    await tester.runAsync(() => seedHarness(db, SeedProfile.typical, 'salvia_lino'));
    await pumpHarness(tester, db: db, themeKey: 'salvia_lino', route: '/hoy', idioma: 'es');
    final BuildContext contexto = tester.element(find.byType(Scaffold).last);
    showModalBottomSheet<void>(
      context: contexto,
      useRootNavigator: true,
      builder: (_) => const SizedBox(height: 200, child: Text('hoja')),
    ).ignore();
    await settleHarness(tester);
    expect(find.text('hoja'), findsOneWidget);

    GoRouter.of(contexto).go('nb-selfcare://semana');
    await settleHarness(tester);
    expect(find.text('hoja'), findsNothing);
    await unmountHarness(tester, db);
  });
}
