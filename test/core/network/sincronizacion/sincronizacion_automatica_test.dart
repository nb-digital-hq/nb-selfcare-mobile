import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/clock/clock.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/core/network/sincronizacion/credenciales.dart';
import 'package:nb_selfcare/features/acompanante/application/acompanante.dart';
import 'package:nb_selfcare/features/profile_goals/application/enlace_pc.dart';

import '../../../support/escritorio_sintetico.dart';

void main() {
  late AppDatabase db;
  late EscritorioSintetico pc;
  late ProviderContainer contenedor;

  Future<void> preparar(WidgetTester tester, {required bool vinculado}) async {
    db = AppDatabase(NativeDatabase.memory());
    pc = EscritorioSintetico(epoca: '1' * 32);
    await tester.runAsync(() => db.writeUiPreference(preferenciaEnlacePc, vinculado ? '1' : '0'));
    contenedor = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 12, 12, 9))),
        credencialesDelEnlaceProvider.overrideWithValue(
          CredencialesDelEnlace(AlmacenEmparejado(nodoPc: 'b' * 32)),
        ),
        fabricaDeCanalProvider.overrideWithValue((_) => pc),
      ],
    );
  }

  Future<void> cerrar(WidgetTester tester) async {
    contenedor.dispose();
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  }

  Future<void> esperar(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('abrir la app sincroniza con el PC vinculado', (tester) async {
    await preparar(tester, vinculado: true);
    contenedor.read(sincronizacionAutomaticaProvider);
    await esperar(tester);
    expect(pc.peticiones, greaterThan(0));
    expect(contenedor.read(enlacePcProvider).vinculado, isTrue);
    await cerrar(tester);
  });

  testWidgets('sin vínculo, abrir la app no contacta con nadie', (tester) async {
    await preparar(tester, vinculado: false);
    contenedor.read(sincronizacionAutomaticaProvider);
    await esperar(tester);
    expect(pc.peticiones, 0);
    await cerrar(tester);
  });

  void guardarTelefono(WidgetTester tester) {
    for (final e in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(e);
    }
  }

  Future<void> marcarCompra(WidgetTester tester) => tester.runAsync(
    () =>
        contenedor.read(acompananteProvider.notifier).marcar('2026-12-07', 'huevo', comprado: true),
  );

  testWidgets('una casilla de la compra sale a los dos segundos', (tester) async {
    await preparar(tester, vinculado: true);
    contenedor.read(sincronizacionAutomaticaProvider);
    await esperar(tester);
    final antes = pc.peticiones;
    await marcarCompra(tester);
    await esperar(tester);
    expect(pc.peticiones, antes);
    await tester.pump(const Duration(seconds: 2));
    await esperar(tester);
    expect(pc.peticiones, greaterThan(antes));
    await cerrar(tester);
  });

  testWidgets('una escritura que no es para el PC no lo despierta', (tester) async {
    await preparar(tester, vinculado: true);
    contenedor.read(sincronizacionAutomaticaProvider);
    await esperar(tester);
    final antes = pc.peticiones;
    await tester.runAsync(() => db.writeUiPreference('prueba', '1'));
    await tester.pump(const Duration(seconds: 3));
    await esperar(tester);
    expect(pc.peticiones, antes);
    await cerrar(tester);
  });

  testWidgets('anotar y guardar el teléfono enseguida también lo envía', (tester) async {
    await preparar(tester, vinculado: true);
    contenedor.read(sincronizacionAutomaticaProvider);
    await esperar(tester);
    final antes = pc.peticiones;
    await marcarCompra(tester);
    await tester.pump(const Duration(milliseconds: 100));
    guardarTelefono(tester);
    await esperar(tester);
    expect(pc.peticiones, greaterThan(antes));
    for (final e in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(e);
    }
    await esperar(tester);
    await cerrar(tester);
  });

  testWidgets('una escritura con la app en segundo plano no sincroniza hasta volver', (
    tester,
  ) async {
    await preparar(tester, vinculado: true);
    contenedor.read(sincronizacionAutomaticaProvider);
    await esperar(tester);
    for (final e in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(e);
    }
    final antes = pc.peticiones;
    await tester.runAsync(() => db.writeUiPreference('prueba', '1'));
    await esperar(tester);
    await tester.pump(const Duration(minutes: 6));
    await esperar(tester);
    expect(pc.peticiones, antes);
    for (final e in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(e);
    }
    await esperar(tester);
    expect(pc.peticiones, greaterThan(antes));
    await cerrar(tester);
  });
}
