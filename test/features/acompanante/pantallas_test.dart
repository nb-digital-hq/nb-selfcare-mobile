import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/core/domain/enums.dart';
import 'package:nb_selfcare/features/acompanante/application/acompanante.dart';

import '../../support/app_harness.dart';

void main() {
  Future<(AppDatabase, ProviderContainer)> abrir(
    WidgetTester tester,
    String ruta, {
    SeedProfile seed = SeedProfile.typical,
    String idioma = 'es',
  }) async {
    final AppDatabase db = harnessDatabase();
    await tester.runAsync(() => seedHarness(db, seed, 'salvia_lino'));
    final ProviderContainer c = await pumpHarness(
      tester,
      db: db,
      themeKey: 'salvia_lino',
      route: ruta,
      idioma: idioma,
    );
    return (db, c);
  }

  testWidgets('la compra se marca y se añade algo propio', (WidgetTester tester) async {
    final (AppDatabase db, ProviderContainer c) = await abrir(tester, '/compra');
    expect(find.text('0 de 4 en el carrito'), findsOneWidget);
    expect(find.text('1,2 kg'), findsOneWidget);
    expect(find.text('× 5'), findsOneWidget);
    expect(find.text('750 ml'), findsOneWidget);
    await tester.tap(find.text('Huevos'));
    await settleHarness(tester, rounds: 2);
    expect(find.text('1 de 4 en el carrito'), findsOneWidget);
    expect(c.read(acompananteProvider).marcas, <String, bool>{'2026-10-26|huevo': true});

    await tester.dragUntilVisible(
      find.byType(TextField),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.enterText(find.byType(TextField), 'Café');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settleHarness(tester, rounds: 2);
    expect(find.text('1 de 5 en el carrito'), findsOneWidget);
    await unmountHarness(tester, db);
  });

  testWidgets('sin ordenador, la compra explica cómo llega y deja apuntar', (
    WidgetTester tester,
  ) async {
    final (AppDatabase db, _) = await abrir(tester, '/compra', seed: SeedProfile.fresh);
    expect(find.textContaining('la compra del plan de la semana llega sola'), findsOneWidget);
    expect(find.text('Vincular mi ordenador'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await unmountHarness(tester, db);
  });

  testWidgets('una rutina se hace de principio a fin y se guarda como entrenamiento', (
    WidgetTester tester,
  ) async {
    final (AppDatabase db, _) = await abrir(tester, '/rutinas');
    final int antes = (await tester.runAsync(() => db.select(db.workoutBlocks).get()))!.length;
    await tester.tap(find.text('Empuje'));
    await settleHarness(tester, rounds: 3);
    await tester.tap(find.text('Empezar rutina'));
    await settleHarness(tester, rounds: 3);
    expect(find.text('Flexiones'), findsOneWidget);
    expect(find.text('10 repeticiones'), findsOneWidget);
    expect(find.text('Serie 1 de 2'), findsOneWidget);

    await tester.tap(find.text('Hecha'));
    await tester.pump();
    expect(find.text('Descansa'), findsOneWidget);
    expect(find.text('Sigue: Flexiones, serie 2 de 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Saltar el descanso'));
    await tester.pump();
    await tester.tap(find.text('Hecha'));
    await tester.pump();
    await tester.tap(find.byTooltip('Saltar el descanso'));
    await tester.pump();
    expect(find.text('Plancha'), findsOneWidget);
    expect(find.text('Pausar'), findsOneWidget);
    await tester.tap(find.byTooltip('Saltar esta serie'));
    await tester.pump();

    await tester.tap(find.text('Guardar entrenamiento'));
    await settleHarness(tester, rounds: 3);
    final List<WorkoutBlock> filas = (await tester.runAsync(
      () => db.select(db.workoutBlocks).get(),
    ))!;
    expect(filas.length, antes + 1);
    expect(filas.last.category, WorkoutCategory.calisthenics);
    expect(find.text('Listas para empezar'), findsOneWidget);
    await unmountHarness(tester, db);
  });

  testWidgets('los nombres salen en el idioma de la app', (WidgetTester tester) async {
    final (AppDatabase db, _) = await abrir(tester, '/compra', idioma: 'en');
    expect(find.text('Shopping list'), findsOneWidget);
    expect(find.text('Huevos (en)'), findsOneWidget);
    await unmountHarness(tester, db);
  });
}
