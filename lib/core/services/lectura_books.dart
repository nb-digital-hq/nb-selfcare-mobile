import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/utils/current_date_provider.dart';
import '../database/app_database.dart';

/// Hábito «Leer» con NB Books Mobile (contrato de integración de la suite 1.1).
///
/// Opcional y apagado de fábrica, como «Contar la lectura de NB Books» en el escritorio
/// (`src-tauri/src/puentes.rs`, `interpretar_lectura`). NB Books Mobile entrega su
/// `lectura-v1.json` por su proveedor firmado `com.nbbooks.nb_books_mobile.suite`
/// (método `lectura`); nada sale del teléfono. El hábito se da por hecho con la meta de
/// NB Books o, sin meta, con [minutosLectura] minutos.

/// Minutos que cuentan como «Leer» hecho cuando NB Books no tiene meta (igual que el PC).
const int minutosLectura = 10;

/// Lo leído hoy según NB Books Mobile.
class LecturaHoy {
  const LecturaHoy({required this.minutosHoy, required this.rachaDias, required this.metaMinutos});

  final int minutosHoy;
  final int rachaDias;

  /// La meta diaria de NB Books, o cero si no hay.
  final int metaMinutos;

  /// Minutos que hacen falta hoy.
  int get objetivo => metaMinutos > 0 ? metaMinutos : minutosLectura;
  bool get hecho => minutosHoy >= objetivo;
}

/// Estado de la conexión con NB Books Mobile.
enum EstadoBooks { ausente, sinPermiso, sinDatos, listo }

class LecturaBooks {
  LecturaBooks(this._db, {MethodChannel? canal})
    : _canal = canal ?? const MethodChannel('com.nb.selfcare/suite');

  static const String preferencia = 'suite_lectura_books';
  final AppDatabase _db;
  final MethodChannel _canal;

  Future<bool> activo() async => await _db.readUiPreference(preferencia) == 'true';
  Future<void> fijar(bool si) => _db.writeUiPreference(preferencia, si ? 'true' : 'false');

  /// Interpreta `lectura-v1.json`: versión 1, de `nb.books`. Un archivo de otro día
  /// cuenta como cero minutos hoy (la racha se conserva para enseñarla).
  static LecturaHoy? interpretar(String json, DateTime hoy) {
    final Object? v;
    try {
      v = jsonDecode(json);
    } on FormatException {
      return null;
    }
    if (v is! Map || v['version'] != 1 || v['app'] != 'nb.books') return null;
    final Map<Object?, Object?> m = v;
    final Object? act = m['actualizado'];
    final DateTime? dia = switch (act) {
      final int s when s >= 0 => DateTime.fromMillisecondsSinceEpoch(s * 1000),
      final String t => DateTime.tryParse(t)?.toLocal(),
      _ => null,
    };
    if (dia == null) return null;
    final bool deHoy = dia.year == hoy.year && dia.month == hoy.month && dia.day == hoy.day;
    int acotado(String clave, int tope) {
      final Object? n = m[clave];
      return n is int && n > 0 ? (n > tope ? tope : n) : 0;
    }

    return LecturaHoy(
      minutosHoy: deHoy ? acotado('minutosHoy', 1440) : 0,
      rachaDias: acotado('rachaDias', 36500),
      metaMinutos: acotado('metaMinutos', 1440),
    );
  }

  /// Pide la lectura a NB Books Mobile.
  Future<(EstadoBooks, LecturaHoy?)> leer(DateTime hoy) async {
    if (!Platform.isAndroid) return (EstadoBooks.ausente, null);
    try {
      final Map<Object?, Object?>? r = await _canal.invokeMapMethod<Object?, Object?>(
        'booksLectura',
      );
      final Object? error = r?['error'];
      if (r == null || error == 'SUITE_ABSENT') return (EstadoBooks.ausente, null);
      if (error == 'SUITE_NO_DATA') return (EstadoBooks.sinDatos, null);
      if (error != null) return (EstadoBooks.sinPermiso, null);
      final LecturaHoy? l = interpretar(r['json'] as String? ?? '', hoy);
      return l == null ? (EstadoBooks.sinDatos, null) : (EstadoBooks.listo, l);
    } on PlatformException {
      return (EstadoBooks.ausente, null);
    }
  }
}

final lecturaBooksServiceProvider = Provider<LecturaBooks>(
  (Ref ref) => LecturaBooks(ref.watch(appDatabaseProvider)),
);

/// La lectura de hoy, solo con la función encendida y NB Books Mobile respondiendo.
/// Se vuelve a pedir al volver a la pantalla que la usa y al cambiar el día.
final lecturaBooksHoyProvider = FutureProvider.autoDispose<LecturaHoy?>((Ref ref) async {
  // Se lee de nuevo al volver a la app: lo normal es leer en NB Books y volver aquí, y sin
  // esto el hábito seguiría con los minutos de antes.
  final AppLifecycleListener ciclo = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(ciclo.dispose);
  final DateTime hoy = ref.watch(currentDateProvider);
  final LecturaBooks s = ref.watch(lecturaBooksServiceProvider);
  if (!await s.activo()) return null;
  final (EstadoBooks _, LecturaHoy? l) = await s.leer(hoy);
  return l;
});
