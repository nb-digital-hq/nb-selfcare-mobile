import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/core/database/sincronizacion/motor.dart';
import 'package:nb_selfcare/core/network/sincronizacion/cliente.dart';
import 'package:nb_selfcare/core/network/sincronizacion/credenciales.dart';
import 'package:nb_selfcare/core/network/sincronizacion/sincronizador.dart';

class Memoria implements AlmacenSeguroDeEnlace {
  String? valor = jsonEncode({
    'version': 1,
    'nodo': 'a' * 32,
    'pc': {
      'host': '192.168.1.4',
      'puerto': 43127,
      'huella': base64.encode(List<int>.filled(32, 7)),
      'nodo': 'b' * 32,
      'credencial': 'A' * 43,
    },
  });
  @override
  Future<String?> leer() async => valor;
  @override
  Future<void> escribir(String valor) async => this.valor = valor;
}

/// Escritorio simulado: responde un ciclo vacío y registra el orden de las llamadas.
class CanalSintetico implements CanalDeSincronizacion {
  @override
  Future<Map<String, Object?>> acompanar({
    required String nodo,
    required String credencial,
    required Map<String, Object?> peticion,
  }) async => throw const FalloDeEnlace('UNSUPPORTED');

  CanalSintetico(this.avisar);
  final Future<List<String>> Function(List<String>) avisar;
  final llamadas = <String>[];
  @override
  Future<List<String>> avisarResoluciones({
    required String nodo,
    required String credencial,
    required List<String> registros,
  }) {
    llamadas.add('resoluciones');
    return avisar(registros);
  }

  @override
  Future<Map<String, Object?>> sincronizar({
    required String nodo,
    required String credencial,
    required Map<String, Object?> peticion,
  }) async {
    llamadas.add('sincronizar');
    return {
      'version': 1,
      'epoca': 'c' * 32,
      'reiniciar': false,
      'resultados': <Object?>[],
      'cambios': <Object?>[],
      'cursor': 0,
      'mas': false,
    };
  }

  @override
  void cerrar() {}
}

void main() {
  late AppDatabase db;
  late MotorDeSincronizacion motor;
  final registro = 'd' * 32;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    motor = MotorDeSincronizacion(db);
    await db.customSelect('SELECT 1').get();
    await motor.usarLaDelEquipo(registro);
  });
  tearDown(() => db.close());

  SincronizadorConPc con(CanalSintetico canal) => SincronizadorConPc(
    motor: motor,
    credenciales: CredencialesDelEnlace(Memoria()),
    autorizado: () => true,
    ahora: () => DateTime.utc(2026, 12, 12),
    crearCanal: (_) => canal,
  );

  test('el aviso viaja antes del ciclo y sale de la cola al confirmarse', () async {
    final canal = CanalSintetico((r) async => r);
    await con(canal).sincronizar();
    expect(canal.llamadas.first, 'resoluciones');
    expect(canal.llamadas, contains('sincronizar'));
    expect(await motor.resolucionesPendientes(), isEmpty);
    // Sin nada en cola no se vuelve a avisar.
    canal.llamadas.clear();
    await con(canal).sincronizar();
    expect(canal.llamadas, isNot(contains('resoluciones')));
  });

  test('un escritorio anterior o un fallo de red no detienen la sincronización', () async {
    for (final codigo in ['UNSUPPORTED', 'NETWORK_FAILURE']) {
      final canal = CanalSintetico((_) async => throw FalloDeEnlace(codigo));
      await con(canal).sincronizar();
      expect(canal.llamadas, contains('sincronizar'));
      expect(await motor.resolucionesPendientes(), [registro]);
    }
  });

  test('sin consentimiento se detiene todo', () async {
    final canal = CanalSintetico((_) async => throw const FalloDeEnlace('CONSENT_REQUIRED'));
    await expectLater(con(canal).sincronizar(), throwsA(isA<FalloDeEnlace>()));
    expect(canal.llamadas, isNot(contains('sincronizar')));
    expect(await motor.resolucionesPendientes(), [registro]);
  });
}
