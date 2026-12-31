import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/core/services/suite_service.dart';

void main() {
  late AppDatabase db;
  late Directory dir;
  DateTime ahora = DateTime.utc(2026, 12, 22, 10);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('suite_');
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  SuiteService servicio() => SuiteService(db, documentos: () async => dir, reloj: () => ahora);

  test('el nombre de la copia sigue el patrón que espera NB Hub Mobile', () {
    final String n = SuiteService.nombre(DateTime.utc(2026, 1, 2, 3, 4, 5));
    expect(n, 'nb.selfcare-20260102T030405Z.nbexport');
    expect(SuiteService.patronCopia.hasMatch(n), isTrue);
  });

  test('una copia al día como mucho y se conservan cinco', () async {
    final SuiteService s = servicio();
    expect(await s.copiaSiToca(), isTrue);
    expect(await s.copiaSiToca(), isFalse);
    for (int i = 1; i <= 6; i++) {
      ahora = ahora.add(const Duration(days: 1));
      expect(await s.copiaSiToca(), isTrue);
    }
    final List<String> copias = await s.existentes();
    expect(copias, hasLength(SuiteService.conservar));
    expect(copias.last, SuiteService.nombre(ahora));
    expect(File('${dir.path}/copias/${copias.last}').lengthSync(), greaterThan(0));
  });

  test('el tablero trae metas, anillo y hábitos sin datos clínicos', () async {
    final Map<String, Object?> d = await servicio().datos();
    expect(d.keys, containsAll(<String>['metas', 'habitosHoy', 'anillo', 'copia']));
    final String texto = d.toString();
    for (final String sensible in <String>['peso', 'symptom', 'journal', 'tratamiento']) {
      expect(texto.contains(sensible), isFalse, reason: sensible);
    }
  });
}
