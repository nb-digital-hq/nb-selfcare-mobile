import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';
import 'lectura_books.dart';

/// Puente con NB Hub Mobile (contrato de integración de la suite 1.1).
///
/// Dart prepara lo que el proveedor nativo `com.nb.selfcare.suite` sirve a NB Hub Mobile
/// (solo a apps firmadas con un certificado de la suite, `res/values/nb_suite_certs.xml`):
/// * la instantánea `nb.selfcare` del tablero (metas del día, anillo, hábitos), sin
///   tratamientos, síntomas, diario ni medidas del cuerpo;
/// * las copias automáticas `nb.selfcare-AAAAMMDDTHHMMSSZ.nbexport` en `copias/`, que NB Hub
///   lleva al PC por su relevo de copias. Se hace una al día como mucho y se conservan cinco.
///
/// Sin NB Hub Mobile no pasa nada: el proveedor existe pero nadie lo consulta.
class SuiteService {
  SuiteService(this._db, {Future<Directory> Function()? documentos, DateTime Function()? reloj})
    : _documentos = documentos ?? getApplicationDocumentsDirectory,
      _reloj = reloj ?? DateTime.now;

  static const MethodChannel _canal = MethodChannel('com.nb.selfcare/suite');
  static const String app = 'nb.selfcare';
  static const List<String> acciones = <String>['abrir', 'buscar'];
  static const int conservar = 5;
  static const Duration cadaCuanto = Duration(hours: 24);
  static final RegExp patronCopia = RegExp(r'^nb\.selfcare-\d{8}T\d{6}Z\.nbexport$');

  final AppDatabase _db;
  final Future<Directory> Function() _documentos;
  final DateTime Function() _reloj;
  int _revision = 0;
  String? _ultimo;

  /// Publica el tablero y hace la copia si toca. Nunca lanza.
  Future<void> sincronizar() async {
    try {
      await publicarTablero();
      await copiaSiToca();
    } on Object {
      // El puente es opcional: un fallo nunca interrumpe la app; se reintenta al volver.
    }
  }

  static String clave(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Datos del tablero: mismo esquema que NB SelfCare de escritorio.
  Future<Map<String, Object?>> datos() async {
    final String hoy = clave(_reloj());
    double num(Object? v) => v is double ? v : (v is int ? v.toDouble() : 0);
    final comida = await _db
        .customSelect(
          'SELECT COALESCE(SUM(total_kcal),0) AS k, COALESCE(SUM(total_protein_g),0) AS p '
          'FROM food_logs WHERE date_key = ?',
          variables: <Variable<Object>>[Variable<String>(hoy)],
        )
        .getSingle();
    final resumen = await _db
        .customSelect(
          'SELECT calorie_target_kcal AS k, protein_target_g AS p, water_consumed_ml AS a, '
          'sleep_duration_minutes AS s FROM daily_summaries WHERE date_key = ?',
          variables: <Variable<Object>>[Variable<String>(hoy)],
        )
        .getSingleOrNull();
    final perfil = await _db
        .customSelect(
          'SELECT daily_water_goal_ml AS a, daily_sleep_goal_hours AS s, '
          'current_adaptive_tdee_kcal AS k FROM user_profiles ORDER BY id LIMIT 1',
        )
        .getSingleOrNull();
    final agua = await _db
        .customSelect(
          'SELECT COALESCE(SUM(volume_ml),0) AS a FROM hydration_logs WHERE date_key = ?',
          variables: <Variable<Object>>[Variable<String>(hoy)],
        )
        .getSingle();
    final int bit = 1 << (_reloj().weekday - 1);
    final habitos = await _db
        .customSelect(
          'SELECT COUNT(*) AS total, '
          '(SELECT COUNT(DISTINCT habit_id) FROM habit_logs l JOIN custom_habits h ON h.id = l.habit_id '
          'WHERE l.date_key = ? AND h.is_archived = 0) AS hechos '
          'FROM custom_habits WHERE is_archived = 0 AND (days_of_week_bitmask & ?) != 0',
          variables: <Variable<Object>>[Variable<String>(hoy), Variable<int>(bit)],
        )
        .getSingle();

    final double kcalMeta = num(resumen?.data['k'] ?? perfil?.data['k']);
    final double protMeta = num(resumen?.data['p']);
    final double aguaMeta = num(perfil?.data['a']);
    final double suenoMeta = num(perfil?.data['s']);
    final double aguaHoy = [
      num(resumen?.data['a']),
      num(agua.data['a']),
    ].reduce((a, b) => a > b ? a : b);
    final double suenoH = num(resumen?.data['s']) / 60;
    double parte(double v, double meta) => meta <= 0 ? 0 : (v / meta).clamp(0, 1).toDouble();

    final List<Map<String, Object?>> metas = <Map<String, Object?>>[
      <String, Object?>{
        'nombre': 'kcal',
        'progreso': num(comida.data['k']).round(),
        'objetivo': kcalMeta.round(),
        'unidad': 'kcal',
      },
      <String, Object?>{
        'nombre': 'proteina',
        'progreso': num(comida.data['p']).round(),
        'objetivo': protMeta.round(),
        'unidad': 'g',
      },
      <String, Object?>{
        'nombre': 'agua',
        'progreso': aguaHoy.round(),
        'objetivo': aguaMeta.round(),
        'unidad': 'ml',
      },
      <String, Object?>{
        'nombre': 'sueno',
        'progreso': (suenoH * 10).round() / 10,
        'objetivo': suenoMeta,
        'unidad': 'h',
      },
    ];
    final List<Map<String, Object?>> partes = <Map<String, Object?>>[
      <String, Object?>{'clave': 'comida', 'progreso': parte(num(comida.data['k']), kcalMeta)},
      <String, Object?>{'clave': 'agua', 'progreso': parte(aguaHoy, aguaMeta)},
      <String, Object?>{'clave': 'sueno', 'progreso': parte(suenoH, suenoMeta)},
    ];
    final double anillo =
        partes.map((Map<String, Object?> e) => e['progreso']! as double).reduce((a, b) => a + b) /
        partes.length;
    // «Leer» de NB Books cuenta como un hábito más, como en Cuidado y en el escritorio.
    final LecturaHoy? leer = await _lecturaBooks();
    final int hechos = habitos.data['hechos'] as int? ?? 0;
    final int total = habitos.data['total'] as int? ?? 0;
    return <String, Object?>{
      'metas': metas,
      'habitosHoy': <String, Object?>{
        'hechos': hechos + (leer?.hecho ?? false ? 1 : 0),
        'total': total + (leer == null ? 0 : 1),
      },
      'anillo': <String, Object?>{'progreso': (anillo * 1000).round() / 1000, 'partes': partes},
      'copia': <String, Object?>{'ultima': await _ultimaCopia()},
    };
  }

  /// La lectura de hoy de NB Books, solo con la función encendida; si no responde, nada.
  Future<LecturaHoy?> _lecturaBooks() async {
    final LecturaBooks l = LecturaBooks(_db);
    if (!await l.activo()) return null;
    final (EstadoBooks _, LecturaHoy? hoy) = await l.leer(_reloj());
    return hoy;
  }

  /// Entrega la instantánea al lado nativo solo si cambió.
  Future<void> publicarTablero() async {
    final String cuerpo = jsonEncode(await datos());
    if (cuerpo == _ultimo) return;
    _revision++;
    final String instantanea = jsonEncode(<String, Object?>{
      'app': app,
      'revision': _revision,
      'actualizado': _reloj().millisecondsSinceEpoch ~/ 1000,
      'datos': jsonDecode(cuerpo),
      'acciones': acciones,
    });
    final String contrato = jsonEncode(<String, Object?>{
      'app': app,
      'contrato': '1.1',
      'modulos': <String>[],
      'ambitos': <String>[],
      'acciones': acciones,
    });
    if (!Platform.isAndroid) return;
    await _canal.invokeMethod<void>('publicar', <String, String>{
      'tablero': instantanea,
      'contrato': contrato,
    });
    _ultimo = cuerpo;
  }

  Future<Directory> carpetaCopias() async =>
      Directory(p.join((await _documentos()).path, 'copias'));

  Future<String?> _ultimaCopia() async {
    final List<String> n = await existentes();
    if (n.isEmpty) return null;
    final String s = n.last.substring('nb.selfcare-'.length, n.last.length - '.nbexport'.length);
    return '${s.substring(0, 4)}-${s.substring(4, 6)}-${s.substring(6, 8)}T${s.substring(9, 11)}:${s.substring(11, 13)}:${s.substring(13, 15)}Z';
  }

  /// Copias válidas, de la más antigua a la más reciente.
  Future<List<String>> existentes() async {
    final Directory d = await carpetaCopias();
    if (!d.existsSync()) return <String>[];
    return d
        .listSync()
        .whereType<File>()
        .map((File f) => p.basename(f.path))
        .where(patronCopia.hasMatch)
        .toList()
      ..sort();
  }

  /// Las copias automáticas con su fecha, de la más reciente a la más antigua.
  Future<List<({File archivo, DateTime fecha})>> guardadas() async {
    final String carpeta = (await carpetaCopias()).path;
    return <({File archivo, DateTime fecha})>[
      for (final String n in (await existentes()).reversed)
        (archivo: File(p.join(carpeta, n)), fecha: fechaDe(n)),
    ];
  }

  /// La fecha que lleva el nombre de una copia, en la hora del teléfono.
  static DateTime fechaDe(String nombre) {
    final String s = nombre.substring('nb.selfcare-'.length);
    int n(int a, int b) => int.parse(s.substring(a, b));
    return DateTime.utc(n(0, 4), n(4, 6), n(6, 8), n(9, 11), n(11, 13), n(13, 15)).toLocal();
  }

  static String nombre(DateTime t) {
    final DateTime u = t.toUtc();
    String d(int v, [int n = 2]) => v.toString().padLeft(n, '0');
    return 'nb.selfcare-${d(u.year, 4)}${d(u.month)}${d(u.day)}T${d(u.hour)}${d(u.minute)}${d(u.second)}Z.nbexport';
  }

  /// Hace una copia si la última tiene más de un día, y rota a las cinco más recientes.
  Future<bool> copiaSiToca({bool forzar = false}) async {
    final List<String> ya = await existentes();
    final String? ultima = await _ultimaCopia();
    if (!forzar &&
        ultima != null &&
        _reloj().toUtc().difference(DateTime.parse(ultima)) < cadaCuanto) {
      return false;
    }
    final Directory d = await carpetaCopias();
    d.createSync(recursive: true);
    final String destino = p.join(d.path, nombre(_reloj()));
    final String temporal = '$destino.tmp';
    final File t = File(temporal);
    if (t.existsSync()) t.deleteSync();
    await _db.customStatement('VACUUM INTO ?', <Object>[temporal]);
    t.renameSync(destino);
    final List<String> todas = <String>[...ya, p.basename(destino)]..sort();
    for (final String viejo in todas.take((todas.length - conservar).clamp(0, todas.length))) {
      File(p.join(d.path, viejo)).deleteSync();
    }
    return true;
  }
}

final suiteServiceProvider = Provider<SuiteService>(
  (ref) => SuiteService(ref.watch(appDatabaseProvider)),
);
