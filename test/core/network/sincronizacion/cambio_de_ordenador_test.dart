import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/core/database/sincronizacion/motor.dart';
import 'package:nb_selfcare/core/domain/enums.dart';
import 'package:nb_selfcare/core/network/sincronizacion/cliente.dart';
import 'package:nb_selfcare/core/network/sincronizacion/credenciales.dart';
import 'package:nb_selfcare/core/network/sincronizacion/sincronizador.dart';
import 'package:nb_selfcare/core/sync/contrato.dart';

import '../../../support/escritorio_sintetico.dart';

Future<int> entero(AppDatabase db, String sql) async =>
    (await db.customSelect(sql).getSingle()).data.values.single as int;

Future<void> perfil(AppDatabase db, String nombre, {double meta = 70}) => db
    .into(db.userProfiles)
    .insert(
      UserProfilesCompanion.insert(
        name: nombre,
        birthDate: DateTime(1990, 5, 4),
        biologicalSex: BiologicalSex.female,
        heightCm: 165,
        targetWeightKg: meta,
        createdAt: Value(DateTime(2026, 10)),
      ),
    );

Future<void> agua(AppDatabase db, int hora, int ml) => db.customStatement(
  'INSERT INTO hydration_logs (date_key, logged_at, volume_ml) '
  "VALUES ('2026-11-20', '2026-11-20T${'$hora'.padLeft(2, '0')}:00:00.000', $ml)",
);

Future<void> resumenDelDia(AppDatabase db, String dia, int pasos) => db.customStatement(
  'INSERT INTO daily_summaries (date_key, steps_count, calorie_target_kcal, protein_target_g, '
  "carbs_target_g, fat_target_g) VALUES ('$dia', $pasos, 2000, 100, 200, 60)",
);

/// Pasa al escritorio lo que tendría una instalación propia, con identidades distintas.
Future<void> llenar(EscritorioSintetico pc, Future<void> Function(AppDatabase) datos) async {
  final db = AppDatabase(NativeDatabase.memory());
  await datos(db);
  for (final c in await MotorDeSincronizacion(db).pendientes()) {
    pc.poner(c.registro, c.entidad.codigo, c.datos);
  }
  await db.close();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final viejo = 'b' * 32;
  final nuevo = 'd' * 32;
  late AppDatabase db;
  late MotorDeSincronizacion motor;
  late AlmacenEmparejado almacen;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    motor = MotorDeSincronizacion(db);
    almacen = AlmacenEmparejado(nodoPc: viejo);
    await db.customSelect('SELECT 1').get();
  });
  tearDown(() => db.close());

  Future<ResumenDeSincronizacion> sincronizar(EscritorioSintetico pc) => SincronizadorConPc(
    motor: motor,
    credenciales: CredencialesDelEnlace(almacen),
    autorizado: () => true,
    ahora: () => DateTime.utc(2026, 12, 12),
    crearCanal: (_) => pc,
  ).sincronizar();

  test(
    'un ordenador nuevo recibe el historial completo, también lo que vino del anterior',
    () async {
      await perfil(db, 'Persona de prueba');
      await agua(db, 9, 250);
      await agua(db, 12, 300);
      final pc1 = EscritorioSintetico(epoca: '1' * 32);
      await llenar(pc1, (otra) => agua(otra, 20, 500));
      await sincronizar(pc1);
      expect(await entero(db, 'SELECT sum(volume_ml) FROM hydration_logs'), 1050);

      almacen.emparejar(nuevo);
      final pc2 = EscritorioSintetico(epoca: '2' * 32);
      await llenar(pc2, (otra) async {
        await perfil(otra, 'Persona de prueba');
        await agua(otra, 22, 100);
      });
      await sincronizar(pc2);
      expect(await entero(db, 'SELECT sum(volume_ml) FROM hydration_logs'), 1150);
      final enPc2 = pc2.de('agua').map((f) => f.datos!['volume_ml']).toList()..sort();
      expect(enPc2, [100, 250, 300, 500]);
      // Repetir el ciclo no vuelve a enviar nada.
      pc2.lotes.clear();
      await sincronizar(pc2);
      expect(pc2.lotes, isEmpty);
      expect((await motor.resumen()).pendientes, 0);
    },
  );

  test('un ordenador nuevo no añade una segunda persona al teléfono', () async {
    await perfil(db, 'Persona de prueba', meta: 62);
    await sincronizar(EscritorioSintetico(epoca: '1' * 32));

    almacen.emparejar(nuevo);
    final pc2 = EscritorioSintetico(epoca: '2' * 32);
    await llenar(pc2, (otra) => perfil(otra, 'Persona de prueba', meta: 80));
    final resumen = await sincronizar(pc2);
    expect(await entero(db, 'SELECT count(*) FROM user_profiles'), 1);
    expect(pc2.de('perfil'), hasLength(1));
    // Las dos versiones se conservan hasta que la persona elija.
    expect(await entero(db, 'SELECT CAST(target_weight_kg AS INTEGER) FROM user_profiles'), 62);
    expect(resumen.enRevision, 1);
  });

  test('el mismo día con otra identidad no detiene la sincronización para siempre', () async {
    await resumenDelDia(db, '2026-11-20', 9000);
    await sincronizar(EscritorioSintetico(epoca: '1' * 32));

    almacen.emparejar(nuevo);
    final pc2 = EscritorioSintetico(epoca: '2' * 32);
    await llenar(pc2, (otra) async {
      await resumenDelDia(otra, '2026-11-20', 0);
      await agua(otra, 22, 100);
    });
    await sincronizar(pc2);
    expect(await entero(db, 'SELECT steps_count FROM daily_summaries'), 9000);
    expect(await entero(db, 'SELECT count(*) FROM hydration_logs'), 1);
  });

  test('un corte durante la primera lectura no deja el historial sin ofrecer', () async {
    await agua(db, 9, 250);
    await sincronizar(EscritorioSintetico(epoca: '1' * 32));
    almacen.emparejar(nuevo);
    final pc2 = EscritorioSintetico(epoca: '2' * 32, limite: 1)..cortarEnPeticion = 2;
    await llenar(pc2, (otra) async {
      await agua(otra, 20, 100);
      await agua(otra, 21, 100);
      await agua(otra, 22, 100);
    });
    await expectLater(sincronizar(pc2), throwsA(isA<FalloDeEnlace>()));
    await sincronizar(pc2);
    expect(pc2.de('agua').map((f) => f.datos!['volume_ml']), contains(250));
    expect(await entero(db, 'SELECT count(*) FROM hydration_logs'), 4);
  });

  test('con el historial restaurado en el ordenador nuevo no aparecen conflictos', () async {
    await agua(db, 9, 250);
    await agua(db, 12, 300);
    final pc1 = EscritorioSintetico(epoca: '1' * 32);
    await sincronizar(pc1);
    almacen.emparejar(nuevo);
    // La copia del ordenador anterior trae las mismas identidades y revisiones.
    final pc2 = EscritorioSintetico(epoca: '2' * 32);
    pc1.filas.forEach((r, f) => pc2.poner(r, f.entidad, f.datos, revision: f.revision));
    final resumen = await sincronizar(pc2);
    expect(resumen.enRevision, 0);
    expect(pc2.conflictos, isEmpty);
    expect(await entero(db, 'SELECT count(*) FROM hydration_logs'), 2);
  });

  test('al restaurar una copia antigua en el ordenador vuelve lo registrado después', () async {
    final pc = EscritorioSintetico(epoca: '1' * 32);
    await agua(db, 9, 250);
    await sincronizar(pc);
    final registroViejo = pc.filas.keys.single;
    await agua(db, 12, 300);
    await db.customStatement('UPDATE hydration_logs SET volume_ml = 275 WHERE volume_ml = 250');
    await sincronizar(pc);
    expect(pc.de('agua'), hasLength(2));

    // Copia anterior: solo el primer registro, en su primera versión.
    pc
      ..epoca = '3' * 32
      ..filas.removeWhere((r, _) => r != registroViejo);
    final previo = pc.filas[registroViejo]!;
    pc.poner(registroViejo, previo.entidad, {...previo.datos!, 'volume_ml': 250}, revision: 1);
    await sincronizar(pc);
    final ml = pc.de('agua').map((f) => f.datos!['volume_ml']).toList()..sort();
    expect(ml, [275, 300]);
    expect(pc.conflictos, isEmpty);
    expect(await entero(db, 'SELECT sum(volume_ml) FROM hydration_logs'), 575);
  });

  test('con más de un lote pendiente, lo del teléfono no se sustituye en silencio', () async {
    for (var i = 0; i < 230; i++) {
      await db.customStatement(
        'INSERT INTO hydration_logs (date_key, logged_at, volume_ml) '
        "VALUES ('2026-10-01', '2026-10-01T10:00:00.${'$i'.padLeft(3, '0')}', 200)",
      );
    }
    await resumenDelDia(db, '2026-11-20', 9000);
    await perfil(db, 'Persona de prueba', meta: 62);
    final pc = EscritorioSintetico(epoca: '1' * 32);
    await llenar(pc, (otra) async {
      await resumenDelDia(otra, '2026-11-20', 0);
      await perfil(otra, 'Persona de prueba', meta: 80);
    });
    final resumen = await sincronizar(pc);
    expect(await entero(db, 'SELECT steps_count FROM daily_summaries'), 9000);
    expect(await entero(db, 'SELECT CAST(target_weight_kg AS INTEGER) FROM user_profiles'), 62);
    expect(await entero(db, 'SELECT count(*) FROM user_profiles'), 1);
    expect(resumen.enRevision, 2);
    expect(pc.de('agua'), hasLength(230));
  });

  test('un lote nunca pasa del máximo ni deja fuera lo que necesita', () async {
    for (var i = 0; i < 199; i++) {
      await db.customStatement(
        'INSERT INTO hydration_logs (date_key, logged_at, volume_ml) '
        "VALUES ('2026-10-01', '2026-10-01T10:00:00.${'$i'.padLeft(3, '0')}', 200)",
      );
    }
    // Un alimento del catálogo tiene identidad, pero no está en el diario: solo viaja como
    // dependencia de la comida que lo usa.
    await db.customStatement(
      'INSERT INTO food_items (name, source, kcal_per100g, protein_per100g, carbs_per100g, '
      "fat_per100g) VALUES ('Manzana', 'usda_seed', 52, 0.3, 14, 0.2)",
    );
    await db.customStatement(
      'INSERT INTO food_logs (date_key, logged_at, meal_type, food_item_id, grams_consumed, '
      'total_kcal, total_protein_g, total_carbs_g, total_fat_g, total_fiber_g, total_sodium_mg, '
      'total_potassium_mg, total_magnesium_mg) '
      "SELECT '2026-10-02', '2026-10-02T13:00:00.000', 'lunch', id, 150, 78, 0, 21, 0, 3, 1, 160, 8 "
      'FROM food_items',
    );
    final pc = EscritorioSintetico(epoca: '1' * 32);
    await sincronizar(pc);
    expect(pc.lotes.map((l) => l.length), everyElement(lessThanOrEqualTo(maxCambiosPorLote)));
    for (final lote in pc.lotes) {
      final aqui = {for (final c in lote) c['registro']};
      for (final c in lote.where((c) => c['entidad'] == 'comida')) {
        expect(aqui, contains((c['datos']! as Map)['food_item_id']));
      }
    }
    expect(pc.de('comida'), hasLength(1));
  });

  test('en la primera unión se puede elegir la versión del ordenador', () async {
    // El teléfono propone su perfil sin haberlo compartido nunca y el escritorio lo
    // reconoce como el mismo, con otro contenido.
    await perfil(db, 'Persona de prueba', meta: 62);
    final propio = (await motor.pendientes()).single;
    final pc = EscritorioSintetico(epoca: '1' * 32)
      ..poner(propio.registro, 'perfil', {...propio.datos!, 'target_weight_kg': 80.0});
    expect((await sincronizar(pc)).enRevision, 1);
    await motor.usarLaDelEquipo(propio.registro);
    await sincronizar(pc);
    expect((await motor.resumen()).enRevision, 0);
    expect((await motor.resumen()).pendientes, 0);
    expect(await entero(db, 'SELECT CAST(target_weight_kg AS INTEGER) FROM user_profiles'), 80);
  });

  test('una página del escritorio 1.0 algo mayor que el máximo se admite', () async {
    final pc = EscritorioSintetico(epoca: '1' * 32, limite: maxCambiosPorLote + 2);
    await llenar(pc, (otra) async {
      for (var i = 0; i < 202; i++) {
        await otra.customStatement(
          'INSERT INTO hydration_logs (date_key, logged_at, volume_ml) '
          "VALUES ('2026-10-01', '2026-10-01T10:00:00.${'$i'.padLeft(3, '0')}', 200)",
        );
      }
    });
    // `pendientes` entrega 200; se completan a mano hasta pasar del máximo.
    for (var i = 0; pc.filas.length < 202; i++) {
      pc.poner('$i'.padLeft(32, 'f'), 'agua', {
        'date_key': '2026-10-02',
        'logged_at': '2026-10-02T10:00:0$i.000',
        'volume_ml': 200,
      });
    }
    await sincronizar(pc);
    expect(await entero(db, 'SELECT count(*) FROM hydration_logs'), 202);
  });

  test('un registro que llega antes que su referencia se escribe cuando esta aparece', () async {
    final pc = EscritorioSintetico(epoca: '1' * 32, limite: 1);
    final alimento = '7' * 32;
    await db.customStatement(
      'INSERT INTO food_items (name, source, kcal_per100g, protein_per100g, carbs_per100g, '
      "fat_per100g) VALUES ('Modelo', 'custom_user', 52, 0.3, 14, 0.2)",
    );
    final modelo = (await motor.pendientes()).single;
    pc
      ..poner('8' * 32, 'comida', {
        'date_key': '2026-10-02',
        'logged_at': '2026-10-02T13:00:00.000',
        'meal_type': 'lunch',
        'food_item_id': alimento,
        'grams_consumed': 150.0,
        'portion_multiplier': 1.0,
        'total_kcal': 78.0,
        'total_protein_g': 0.0,
        'total_carbs_g': 21.0,
        'total_fat_g': 0.0,
        'total_fiber_g': 3.0,
        'total_sodium_mg': 1.0,
        'total_potassium_mg': 160.0,
        'total_magnesium_mg': 8.0,
        ...await _extrasDeComida(db),
      })
      ..poner(alimento, 'alimento', {...modelo.datos!, 'name': 'Del ordenador'});
    await sincronizar(pc);
    expect(await entero(db, 'SELECT count(*) FROM food_logs'), 1);
  });
}

/// Columnas de comida del contrato que esta prueba no nombra, con su valor por defecto.
Future<Map<String, Object?>> _extrasDeComida(AppDatabase db) async {
  const nombradas = {
    'date_key', 'logged_at', 'meal_type', 'food_item_id', 'grams_consumed', //
    'portion_multiplier', 'total_kcal', 'total_protein_g', 'total_carbs_g', 'total_fat_g',
    'total_fiber_g', 'total_sodium_mg', 'total_potassium_mg', 'total_magnesium_mg',
  };
  final t = tablaDeEntidad(EntidadSincronizada.comida)!;
  return {
    for (final c in t.columnas)
      if (!nombradas.contains(c.nombre))
        c.nombre: c.nulo
            ? null
            : switch (c.tipo) {
                TipoDeColumna.texto => '',
                TipoDeColumna.booleano => false,
                TipoDeColumna.entero => 0,
                TipoDeColumna.real => 0.0,
              },
  };
}
