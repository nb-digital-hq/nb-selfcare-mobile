import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/app/app_sync_coordinator.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/core/platform/notification_gateway.dart';
import 'package:nb_selfcare/features/care/application/treatment_service.dart';
import 'package:nb_selfcare/features/widgets/widgets_inicio.dart';

import '../support/app_harness.dart';
import '../support/fake_platform.dart';
import '../support/test_container.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel canal = MethodChannel('com.nb.selfcare/widgets');
  final Map<String, List<Map<String, Object?>>> publicado = <String, List<Map<String, Object?>>>{};
  late AppDatabase db;
  late FakeNotificationGateway avisos;
  late ProviderContainer c;

  /// Espera a que los tres hayan llegado y no quede nada en camino.
  Future<void> quieto() async {
    int antes = -1;
    for (int i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final int ahora = publicado.values.fold(0, (int n, List<Object?> v) => n + v.length);
      if (ahora == antes && publicado.length >= 4) return;
      antes = ahora;
    }
  }

  setUp(() async {
    publicado.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      canal,
      (MethodCall m) async {
        if (m.method == 'publicar') {
          final Map<Object?, Object?> a = m.arguments as Map<Object?, Object?>;
          (publicado[a['cual']! as String] ??= <Map<String, Object?>>[]).add(
            jsonDecode(a['datos']! as String) as Map<String, Object?>,
          );
        }
        return null;
      },
    );
    db = harnessDatabase();
    await seedHarness(db, SeedProfile.typical, 'salvia_lino');
    avisos = FakeNotificationGateway();
    c = createTestContainer(db, now: harnessNow, notifications: avisos);
  });

  tearDown(() async {
    c.dispose();
    await db.close();
  });

  test('cada widget recibe lo suyo al abrir, y nada más si nada cambia', () async {
    final int id = (await c
        .read(treatmentServiceProvider)
        .save(
          const TreatmentDraft(
            name: 'Vitamina D',
            dosage: '1 cápsula',
            kind: TreatmentKind.supplement,
            times: <int>[540, 1260],
          ),
        ))!;
    c.read(widgetsDeInicioProvider).iniciar();
    await quieto();
    expect(publicado['agua']!.last, containsPair('ml', 1000));
    expect(publicado['agua']!.last, containsPair('meta', 2500));
    expect(publicado['agua']!.last, containsPair('dia', '2026-10-26'));
    expect(publicado['agua']!.last, containsPair('de', 'de {n} ml'));
    expect(publicado['ayuno']!.last, containsPair('horas', 16));
    expect(publicado['ayuno']!.last, containsPair('meta', '16 h a las 15:10'));
    final List<Object?> programa = publicado['tomas']!.last['programa']! as List<Object?>;
    expect(
      programa,
      contains(
        equals(<String, Object?>{
          'id': id,
          'nombre': 'Vitamina D',
          'dosis': '1 cápsula',
          'dias': 127,
          'horas': <int>[540, 1260],
        }),
      ),
    );
    // El de fábrica y, al leer el perfil, el suyo.
    expect(publicado['tema'], hasLength(2));

    final int antes = publicado['agua']!.length;
    await db.writeUiPreference('otra_cosa', 'x');
    await quieto();
    expect(publicado['agua'], hasLength(antes));
  });

  test('lo pulsado con la app cerrada se apunta con su hora y vuelve al widget', () async {
    final TreatmentService s = c.read(treatmentServiceProvider);
    final int id = (await s.save(
      const TreatmentDraft(
        name: 'Hierro',
        dosage: '',
        kind: TreatmentKind.medication,
        times: <int>[480],
      ),
    ))!;
    c.read(widgetsDeInicioProvider).iniciar();
    await quieto();
    final DateTime ayer = DateTime(2026, 10, 25, 22, 5);
    final DateTime hoy = DateTime(2026, 10, 26, 8, 3);
    avisos.pendingActions = <ReminderActionEvent>[
      ReminderActionEvent(key: 'water:500', at: ayer),
      ReminderActionEvent(key: 'dose:99999:480', at: hoy), // borrado desde entonces
      ReminderActionEvent(key: 'water:nada', at: hoy),
      ReminderActionEvent(key: 'dose:$id:480', at: hoy),
      ReminderActionEvent(key: 'water:250', at: hoy),
    ];
    await c.read(appSyncCoordinatorProvider).aplicarPulsado();
    await quieto();
    expect(publicado['agua']!.last, containsPair('ml', 1250));
    expect(publicado['tomas']!.last['resueltas'], contains('dose:$id:480'));
    final List<HydrationLog> vasos = await db.select(db.hydrationLogs).get();
    expect(
      vasos.map((HydrationLog v) => (v.dateKey, v.volumeMl, v.loggedAt)),
      containsAll(<(String, int, DateTime)>[('2026-10-25', 500, ayer), ('2026-10-26', 250, hoy)]),
    );
  });

  test('un tratamiento en pausa no sale, y sin ayuno se invita a empezar', () async {
    final int id = (await c
        .read(treatmentServiceProvider)
        .save(const TreatmentDraft(name: 'Zinc', dosage: '', kind: TreatmentKind.supplement)))!;
    await c.read(treatmentServiceProvider).setActive(id, active: false);
    await db
        .update(db.fastingSessions)
        .write(FastingSessionsCompanion(actualEndedAt: Value(harnessNow)));
    c.read(widgetsDeInicioProvider).iniciar();
    await quieto();
    expect(jsonEncode(publicado['tomas']!.last), isNot(contains('Zinc')));
    expect(publicado['ayuno']!.last, containsPair('inicio', 0));
    expect(publicado['ayuno']!.last['sin'], contains('Toca para empezar'));
  });
}
