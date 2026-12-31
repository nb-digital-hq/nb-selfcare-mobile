import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/features/acompanante/application/acompanante.dart';
import 'package:nb_selfcare/features/acompanante/application/movimientos.dart';
import 'package:nb_selfcare/features/acompanante/domain/compra.dart';
import 'package:nb_selfcare/features/acompanante/domain/rutina.dart';

import '../../support/entrega_del_pc.dart';
import '../../support/test_container.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  final DateTime lunes = DateTime(2026, 10, 26, 13, 30);

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<(ProviderContainer, Acompanante)> abrir({DateTime? ahora}) async {
    final ProviderContainer c = createTestContainer(db, now: ahora ?? lunes);
    final Acompanante a = c.read(acompananteProvider.notifier);
    await a.listo;
    return (c, a);
  }

  ProductoCompra producto(ProviderContainer c, String clave) => c
      .read(acompananteProvider)
      .compras
      .first
      .productos
      .firstWhere((ProductoCompra p) => p.clave == clave);

  test('recibe la compra y las rutinas y siguen ahí al volver a abrir la app', () async {
    final (ProviderContainer c, Acompanante a) = await abrir();
    await a.intercambiar((_) async => entregaDelPc());
    c.dispose();

    final (ProviderContainer otra, _) = await abrir();
    final EstadoAcompanante e = otra.read(acompananteProvider);
    expect(e.compras.map((CompraSemana s) => s.semana), <String>['2026-10-26', '2026-11-02']);
    expect(e.rutinas.single.nombre, 'Empuje');
    expect(e.ejercicios['plank']!.porTiempo, isTrue);
    expect(producto(otra, 'raro').categoria, CategoriaCompra.despensa);
    otra.dispose();
  });

  test('una casilla marcada sin conexión se entrega una vez y no se pierde', () async {
    final (ProviderContainer c, Acompanante a) = await abrir();
    await a.intercambiar((_) async => entregaDelPc());
    await a.marcar('2026-10-26', 'arroz', comprado: true);
    expect(producto(c, 'arroz').comprado, isTrue);

    // Sin red la casilla sigue marcada y pendiente.
    await expectLater(
      a.intercambiar((_) async => throw const FormatException('corte')),
      throwsFormatException,
    );
    expect(c.read(acompananteProvider).marcas, <String, bool>{'2026-10-26|arroz': true});
    c.dispose();

    final (ProviderContainer otra, Acompanante b) = await abrir();
    expect(producto(otra, 'arroz').comprado, isTrue);
    final List<Object?> enviadas = <Object?>[];
    Future<Map<String, Object?>> pc(Map<String, Object?> p) async {
      enviadas.add(p['marcas']);
      return entregaDelPc(comprado: true);
    }

    await b.intercambiar(pc);
    await b.intercambiar(pc);
    expect(enviadas, <Object?>[
      <Object?>[
        <String, Object?>{'semana': '2026-10-26', 'clave': 'arroz', 'comprado': true},
      ],
      <Object?>[],
    ]);
    expect(producto(otra, 'arroz').comprado, isTrue);
    otra.dispose();
  });

  test('lo que se marca durante el intercambio queda para la próxima vez', () async {
    final (ProviderContainer c, Acompanante a) = await abrir();
    await a.intercambiar((_) async => entregaDelPc());
    await a.marcar('2026-10-26', 'arroz', comprado: true);
    await a.intercambiar((_) async {
      await a.marcar('2026-10-26', 'arroz', comprado: false);
      await a.marcar('2026-10-26', 'huevo', comprado: true);
      return entregaDelPc(comprado: true);
    });
    expect(c.read(acompananteProvider).marcas, <String, bool>{
      '2026-10-26|arroz': false,
      '2026-10-26|huevo': true,
    });
    expect(producto(c, 'arroz').comprado, isFalse);
    expect(producto(c, 'huevo').comprado, isTrue);
    c.dispose();
  });

  test('una entrega igual a la anterior no escribe nada', () async {
    final (ProviderContainer c, Acompanante a) = await abrir();
    await a.intercambiar((_) async => entregaDelPc());
    int escrituras = 0;
    final sub = db.tableUpdates().listen((_) => escrituras++);
    await a.intercambiar((_) async => entregaDelPc());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(escrituras, 0);
    await sub.cancel();
    c.dispose();
  });

  test('una entrega que no se entiende se descarta entera', () async {
    final (ProviderContainer c, Acompanante a) = await abrir();
    await a.intercambiar((_) async => entregaDelPc());
    await a.marcar('2026-10-26', 'arroz', comprado: true);
    for (final Map<String, Object?> mala in <Map<String, Object?>>[
      <String, Object?>{'version': 2},
      <String, Object?>{...entregaDelPc(), 'rutinas': 'no es una lista'},
      <String, Object?>{...entregaDelPc(), 'ejercicios': null},
    ]) {
      await expectLater(a.intercambiar((_) async => mala), throwsFormatException);
    }
    expect(c.read(acompananteProvider).rutinas, hasLength(1));
    expect(c.read(acompananteProvider).marcas, hasLength(1));
    c.dispose();
  });

  test('una semana pasada deja de mostrarse', () async {
    final (ProviderContainer c, Acompanante a) = await abrir();
    await a.intercambiar((_) async => entregaDelPc());
    c.dispose();
    final (ProviderContainer despues, _) = await abrir(ahora: DateTime(2026, 11, 8, 9));
    expect(despues.read(acompananteProvider).compras.map((CompraSemana s) => s.semana), <String>[
      '2026-11-02',
    ]);
    despues.dispose();
  });

  test('la lista propia: sin repetidos ni vacíos, se tacha, se quita y se recupera', () async {
    final (ProviderContainer c, Acompanante a) = await abrir();
    expect(await a.anadir('  Café '), isTrue);
    expect(await a.anadir('café'), isFalse);
    expect(await a.anadir('   '), isFalse);
    expect(await a.anadir('Papel'), isTrue);
    await a.marcarPropio('Café', comprado: true);
    final List<ProductoPropio> antes = c.read(acompananteProvider).propios;
    await a.quitarPropiosComprados();
    expect(c.read(acompananteProvider).propios.map((ProductoPropio p) => p.texto), <String>[
      'Papel',
    ]);
    await a.restaurarPropios(antes);
    c.dispose();
    final (ProviderContainer otra, _) = await abrir();
    expect(
      jsonEncode(<Object?>[
        for (final ProductoPropio p in otra.read(acompananteProvider).propios) p.aJson(),
      ]),
      '[{"texto":"Café","comprado":true},{"texto":"Papel","comprado":false}]',
    );
    otra.dispose();
  });

  group('rutinas', () {
    final List<Rutina> rutinas = listaDe(entregaDelPc()['rutinas'], 9, Rutina.desdeJson);
    final Map<String, EjercicioRutina> ejercicios = ejerciciosDesdeJson(
      entregaDelPc()['ejercicios'],
    );

    test('un día se convierte en series y descansos, sin descanso al final', () {
      final List<PasoRutina> pasos = pasosDeRutina(rutinas.single.del(1), ejercicios);
      expect(
        pasos.map(
          (PasoRutina p) => switch (p) {
            PasoSerie() => '${p.ejercicio} ${p.serie}/${p.series} ${p.cantidad} ${p.porTiempo}',
            PasoDescanso() => 'descanso ${p.segundos}',
          },
        ),
        <String>[
          'pushups 1/2 10 false',
          'descanso 30',
          'pushups 2/2 10 false',
          'descanso 30',
          'plank 1/1 20 true',
        ],
      );
      // 10×3 + 30 + 10×3 + 30 + 20 = 140 s.
      expect(rutinas.single.minutos(1, ejercicios), 2);
    });

    test('toca hoy o el siguiente día con ejercicios, dando la vuelta a la semana', () {
      expect(rutinas.single.dias, <int>[1, 4]);
      expect(rutinas.single.diaQueToca(1), 1);
      expect(rutinas.single.diaQueToca(2), 4);
      expect(rutinas.single.diaQueToca(6), 1);
    });

    test('el catálogo incluido está completo y cada plantilla sabe nombrar lo suyo', () async {
      final ProviderContainer c = createTestContainer(db);
      final CatalogoMovimientos cat = await c.read(movimientosProvider.future);
      expect(cat.plantillas, hasLength(4));
      for (final Rutina r in cat.plantillas) {
        for (final BloqueRutina b in r.bloques) {
          expect(cat.ejercicios[b.ejercicio], isNotNull, reason: b.ejercicio);
          expect(cat.de(b.ejercicio), isNotNull, reason: b.ejercicio);
        }
      }
      for (final Movimiento m in cat.movimientos.values) {
        expect(m.instantes, hasLength(9));
        expect(m.instantes.map((List<double> i) => i.length).toSet(), hasLength(1));
        expect(m.en(0), m.instantes.first);
        final List<double> fin = m.en(1);
        for (final (int i, double v) in m.instantes.last.indexed) {
          expect(fin[i], closeTo(v, 1e-9));
        }
      }
      c.dispose();
    });
  });
}
