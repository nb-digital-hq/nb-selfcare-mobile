import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart' show QueryRow, Variable;
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import '../../sync/contrato.dart';
import '../../sync/esquema_v9.dart';
import '../app_database.dart';

/// Tipo SQLite de una columna compartida, según `adaptadores-v1.json`.
enum TipoDeColumna { texto, real, entero, booleano }

class ColumnaCompartida {
  const ColumnaCompartida(this.nombre, this.tipo, this.nulo);
  final String nombre;
  final TipoDeColumna tipo;
  final bool nulo;
}

class AlternativaNatural {
  const AlternativaNatural(this.columnas, this.excepto);
  final List<String> columnas;
  final Map<String, Object?> excepto;
}

/// Adaptador declarativo de una tabla. Los nombres que llegan a SQL salen de aquí,
/// nunca del escritorio.
class TablaCompartida {
  const TablaCompartida({
    required this.tabla,
    required this.entidad,
    required this.clave,
    required this.unico,
    required this.publicarSi,
    required this.columnas,
    required this.referencias,
    required this.natural,
  });
  final String tabla;
  final EntidadSincronizada entidad;
  final String clave;

  /// Solo existe una fila en toda la base (el perfil, Nibi).
  final bool unico;

  /// Condición SQL de la especificación: lo que no la cumple (el catálogo sembrado) nunca
  /// se ofrece por sí mismo, solo como dependencia de otro registro.
  final String? publicarSi;
  final List<ColumnaCompartida> columnas;
  final Map<String, String> referencias;
  final List<AlternativaNatural> natural;
}

final List<TablaCompartida> tablasCompartidas = _cargar();

List<TablaCompartida> _cargar() {
  final json = jsonDecode(adaptadoresSincronizacionV1) as Map<String, Object?>;
  if (json['version'] != 1) throw StateError('SYNC_SPEC');
  return [
    for (final t in (json['tablas']! as List).cast<Map<String, Object?>>())
      TablaCompartida(
        tabla: t['tabla']! as String,
        entidad: EntidadSincronizada.values.firstWhere((e) => e.codigo == t['entidad']),
        clave: t['clave']! as String,
        unico: t['unico']! as bool,
        publicarSi: t['publicar_si'] as String?,
        columnas: [
          for (final c in (t['columnas']! as List).cast<Map<String, Object?>>())
            ColumnaCompartida(
              c['nombre']! as String,
              TipoDeColumna.values.byName(c['tipo']! as String),
              c['nulo']! as bool,
            ),
        ],
        referencias: (t['referencias']! as Map).cast<String, String>(),
        natural: [
          for (final a in (t['natural']! as List).cast<Map<String, Object?>>())
            AlternativaNatural(
              (a['columnas']! as List).cast<String>(),
              (a['excepto']! as Map).cast<String, Object?>(),
            ),
        ],
      ),
  ];
}

TablaCompartida? tablaDeEntidad(EntidadSincronizada e) {
  for (final t in tablasCompartidas) {
    if (t.entidad == e) return t;
  }
  return null;
}

TablaCompartida? tablaLlamada(String nombre) {
  for (final t in tablasCompartidas) {
    if (t.tabla == nombre) return t;
  }
  return null;
}

class FalloDeSincronizacion implements Exception {
  const FalloDeSincronizacion(this.codigo);
  final String codigo;
  @override
  String toString() => 'FalloDeSincronizacion($codigo)';
}

/// Resultado del escritorio para un cambio enviado.
class ResultadoDelPc {
  const ResultadoDelPc(this.id, this.estado, this.revision);
  final String id;
  final String estado;
  final int revision;
}

/// Claves que la propia base declara únicas: si el escritorio trae otra identidad para la
/// misma clave, es el mismo registro, aunque el de aquí ya se hubiera compartido antes.
const _clavesUnicas = <String, String>{
  'daily_summaries': 'date_key',
  'food_items': 'barcode',
  'coin_ledger': 'date_key,action_type',
  'habit_logs': 'habit_id,date_key',
};

typedef _Equivalente = ({String clave, String registro, int compartida});

/// Un choque con una restricción de la base. Con SQLite en su propio aislado, Drift
/// entrega la excepción original dentro de la suya.
bool _esRestriccion(Object error) {
  final causa = error is DriftRemoteException ? error.remoteCause : error;
  return causa is SqliteException && causa.resultCode == 19;
}

String identificadorAleatorio([Random? azar]) {
  final r = azar ?? Random.secure();
  return List<String>.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

/// Motor del teléfono: prepara sus cambios pendientes y aplica los del escritorio,
/// que es quien reconcilia. Todo ocurre en transacciones `BEGIN IMMEDIATE`.
class MotorDeSincronizacion {
  MotorDeSincronizacion(this._db);
  final AppDatabase _db;

  Future<T> _escritura<T>(Future<T> Function() accion) async {
    final resultado = await _db.exclusively(() async {
      await _db.customStatement('BEGIN IMMEDIATE');
      try {
        final r = await accion();
        await _db.customStatement('COMMIT');
        return r;
      } catch (_) {
        await _db.customStatement('ROLLBACK');
        rethrow;
      }
    });
    return resultado;
  }

  Future<List<QueryRow>> _filas(String sql, [List<Object?> args = const []]) =>
      _db.customSelect(sql, variables: [for (final a in args) _variable(a)]).get();

  Variable<Object> _variable(Object? v) => switch (v) {
    null => const Variable<Object>(null),
    final int n => Variable<int>(n),
    final double x => Variable<double>(x),
    final bool b => Variable<int>(b ? 1 : 0),
    final String s => Variable<String>(s),
    _ => throw const FalloDeSincronizacion('INVALID_INPUT'),
  };

  Future<void> _ejecutar(String sql, [List<Object?> args = const []]) =>
      _db.customStatement(sql, [for (final a in args) a is bool ? (a ? 1 : 0) : a]);

  Future<String?> _identidad(String tabla, String clave) async {
    final f = await _filas(
      'SELECT registro FROM sc_sync_identidades WHERE tabla = ? AND clave = ?',
      [tabla, clave],
    );
    return f.isEmpty ? null : f.single.read<String>('registro');
  }

  /// Instantánea compartida de una fila, con las referencias como identidades estables.
  Future<Map<String, Object?>?> leer(TablaCompartida t, String clave) async {
    final lista = t.columnas.map((c) => '"${c.nombre}"').join(', ');
    final f = await _filas('SELECT $lista FROM "${t.tabla}" WHERE CAST("${t.clave}" AS TEXT) = ?', [
      clave,
    ]);
    if (f.isEmpty) return null;
    final fila = f.single.data;
    final datos = <String, Object?>{};
    for (final c in t.columnas) {
      final v = fila[c.nombre];
      Object? valor;
      if (v == null) {
        valor = null;
      } else if (t.referencias.containsKey(c.nombre)) {
        valor = await _identidad(t.referencias[c.nombre]!, '$v');
        if (valor == null) throw const FalloDeSincronizacion('STORAGE_FAILURE');
      } else {
        valor = switch (c.tipo) {
          TipoDeColumna.booleano => v is int ? v != 0 : v,
          TipoDeColumna.entero => v is double && v == v.truncateToDouble() ? v.toInt() : v,
          TipoDeColumna.real => v is int ? v.toDouble() : v,
          TipoDeColumna.texto => v is String ? v : '$v',
        };
      }
      datos[c.nombre] = valor;
    }
    return datos;
  }

  Future<List<Object?>> _traducir(TablaCompartida t, Map<String, Object?> datos) async {
    if (datos.length != t.columnas.length) throw const FalloDeSincronizacion('INVALID_INPUT');
    final salida = <Object?>[];
    for (final c in t.columnas) {
      if (!datos.containsKey(c.nombre)) throw const FalloDeSincronizacion('INVALID_INPUT');
      final v = datos[c.nombre];
      if (v == null) {
        if (!c.nulo) throw const FalloDeSincronizacion('INVALID_INPUT');
        salida.add(null);
      } else if (t.referencias.containsKey(c.nombre)) {
        if (v is! String || !RegExp(r'^[0-9a-f]{32}$').hasMatch(v)) {
          throw const FalloDeSincronizacion('INVALID_INPUT');
        }
        final destino = tablaLlamada(t.referencias[c.nombre]!)!;
        final local = await _local(destino, v);
        if (local == null || local.eliminado) throw const FalloDeSincronizacion('INVALID_INPUT');
        salida.add(int.parse(local.clave));
      } else {
        salida.add(switch ((c.tipo, v)) {
          (TipoDeColumna.booleano, final bool b) => b ? 1 : 0,
          (TipoDeColumna.entero, final num n)
              when n == n.truncate() && n.abs() <= maxRevisionCompartida =>
            n.toInt(),
          (TipoDeColumna.real, final num n) when n.isFinite => n.toDouble(),
          (TipoDeColumna.texto, final String s) => s,
          _ => throw const FalloDeSincronizacion('INVALID_INPUT'),
        });
      }
    }
    return salida;
  }

  Future<({String clave, bool eliminado})?> _local(TablaCompartida t, String registro) async {
    final f = await _filas(
      'SELECT tabla, clave, eliminado FROM sc_sync_identidades WHERE registro = ?',
      [registro],
    );
    if (f.isEmpty) return null;
    if (f.single.read<String>('tabla') != t.tabla) {
      throw const FalloDeSincronizacion('INVALID_INPUT');
    }
    final clave = f.single.read<String>('clave');
    final existe = await _filas('SELECT 1 FROM "${t.tabla}" WHERE CAST("${t.clave}" AS TEXT) = ?', [
      clave,
    ]);
    return (clave: clave, eliminado: f.single.read<int>('eliminado') == 1 || existe.isEmpty);
  }

  /// Fila de aquí que es la misma que trae el escritorio con otra identidad. Cuentan las
  /// que nunca se compartieron, las de clave única y, durante una relectura, las que el
  /// escritorio no ha nombrado ([conocidos]): vienen de otro ordenador.
  Future<_Equivalente?> _equivalente(
    TablaCompartida t,
    List<Object?> valores,
    Set<String>? conocidos,
  ) async {
    for (final a in t.natural) {
      final condiciones = <String>[];
      final args = <Object?>[t.tabla];
      var valida = true;
      for (final col in a.columnas) {
        final i = t.columnas.indexWhere((c) => c.nombre == col);
        if (i < 0) {
          valida = false;
          break;
        }
        args.add(valores[i]);
        condiciones.add('f."$col" IS ?');
      }
      a.excepto.forEach((col, excluido) {
        final i = t.columnas.indexWhere((c) => c.nombre == col);
        if (i >= 0 && valores[i] == excluido) valida = false;
      });
      if (!valida || (args.length > 1 && args.skip(1).every((v) => v == null))) continue;
      final donde = condiciones.isEmpty ? '' : ' AND ${condiciones.join(' AND ')}';
      final f = await _filas(
        'SELECT i.clave, i.registro, i.compartida FROM "${t.tabla}" f '
        'JOIN sc_sync_identidades i '
        'ON i.tabla = ? AND i.clave = CAST(f."${t.clave}" AS TEXT) '
        'WHERE i.eliminado = 0$donde ORDER BY i.compartida, i.rowid',
        args,
      );
      final unica = t.unico || _clavesUnicas[t.tabla] == a.columnas.join(',');
      for (final fila in f) {
        final registro = fila.read<String>('registro');
        final compartida = fila.read<int>('compartida');
        if (compartida == 0 || unica || (conocidos != null && !conocidos.contains(registro))) {
          return (clave: fila.read<String>('clave'), registro: registro, compartida: compartida);
        }
      }
    }
    return null;
  }

  static bool _iguales(Map<String, Object?>? a, Map<String, Object?>? b) => a == null || b == null
      ? a == b
      : a.length == b.length && a.keys.every((k) => b.containsKey(k) && a[k] == b[k]);

  /// Si lo de aquí difiere de lo que trae el escritorio y él no lo ha visto. Entonces no se
  /// sustituye: se le propone y, como marca el contrato, la persona decide.
  Future<bool> _sinVer(TablaCompartida t, _Equivalente aqui, Map<String, Object?> datos) async {
    // La misma recompensa ganada en los dos equipos no es una edición que revisar.
    if (t.entidad == EntidadSincronizada.accionNibi) return false;
    if (_iguales(await leer(t, aqui.clave), datos)) return false;
    if (aqui.compartida == 0) {
      final propio = await _filas(
        'SELECT 1 FROM sc_sync_diario WHERE registro = ? AND origen IS NULL',
        [aqui.registro],
      );
      if (propio.isEmpty) return false;
    }
    return !(t.unico && await _deFabrica(t, aqui.clave));
  }

  /// Si la fila conserva los valores por defecto del esquema (Nibi recién instalado).
  Future<bool> _deFabrica(TablaCompartida t, String clave) async {
    final porDefecto = {
      for (final f in await _filas('SELECT name, dflt_value FROM pragma_table_info(?)', [t.tabla]))
        f.read<String>('name'): f.readNullable<String>('dflt_value'),
    };
    final condiciones = <String>[];
    for (final c in t.columnas) {
      final valor = porDefecto[c.nombre];
      if (valor == null && !c.nulo) return false;
      condiciones.add('"${c.nombre}" IS ${valor ?? 'NULL'}');
    }
    final f = await _filas(
      'SELECT 1 FROM "${t.tabla}" WHERE CAST("${t.clave}" AS TEXT) = ? '
      'AND ${condiciones.join(' AND ')}',
      [clave],
    );
    return f.isNotEmpty;
  }

  /// Deja un registro de aquí pendiente de envío sobre la revisión [base] del escritorio.
  Future<void> _ofrecer(String entidad, String registro, int base) async {
    await _ejecutar(
      'UPDATE sc_sync_identidades SET compartida = ?, en_conflicto = 0 WHERE registro = ?',
      [base, registro],
    );
    await _ejecutar(
      'INSERT INTO sc_sync_revisiones (entidad, registro, revision) VALUES (?, ?, ?) '
      'ON CONFLICT (entidad, registro) DO UPDATE SET revision = excluded.revision',
      [entidad, registro, base + 1],
    );
    await _ejecutar(
      'INSERT INTO sc_sync_diario (registro, origen) VALUES (?, NULL) '
      'ON CONFLICT (registro) DO UPDATE SET origen = NULL',
      [registro],
    );
  }

  Future<void> _control(String? origen, String? registro) => _ejecutar(
    'UPDATE sc_sync_control SET aplicando = ?, origen = ?, registro = ? WHERE id = 1',
    [origen == null ? 0 : 1, origen, registro],
  );

  /// Escribe la versión del escritorio tal como llega: sin recompensas ni consumos nuevos.
  /// Devuelve `false` si se conservó la de aquí para proponérsela.
  Future<bool> _escribir(
    String origen,
    CambioSincronizado cambio,
    int revision,
    Set<String>? conocidos,
  ) async {
    final t = tablaDeEntidad(cambio.entidad);
    if (t == null) throw const FalloDeSincronizacion('INVALID_INPUT');
    final registro = cambio.registro;
    var local = await _local(t, registro);
    if ((local == null || local.eliminado) && cambio.operacion == OperacionSincronizada.guardar) {
      final valores = await _traducir(t, cambio.datos!);
      final aqui = await _equivalente(t, valores, conocidos);
      if (aqui != null) {
        // La fila equivalente adopta la identidad del escritorio.
        final conservar = await _sinVer(t, aqui, cambio.datos!);
        if (local != null) {
          await _ejecutar('DELETE FROM sc_sync_diario WHERE registro = ?', [registro]);
          await _ejecutar('DELETE FROM sc_sync_identidades WHERE registro = ?', [registro]);
        }
        await _ejecutar('DELETE FROM sc_sync_revisiones WHERE entidad = ? AND registro = ?', [
          t.entidad.codigo,
          aqui.registro,
        ]);
        await _ejecutar(
          'UPDATE sc_sync_identidades SET registro = ? WHERE tabla = ? AND clave = ?',
          [registro, t.tabla, aqui.clave],
        );
        if (conservar) {
          await _ofrecer(t.entidad.codigo, registro, 0);
          return false;
        }
        local = await _local(t, registro);
      }
    }
    await _control(origen, registro);
    try {
      if (cambio.operacion == OperacionSincronizada.eliminar) {
        if (local != null && !local.eliminado) {
          final antes = await leer(t, local.clave);
          await _ejecutar('DELETE FROM "${t.tabla}" WHERE CAST("${t.clave}" AS TEXT) = ?', [
            local.clave,
          ]);
          await _proyectar(t, antes, null);
        }
      } else {
        final datos = cambio.datos!;
        final valores = await _traducir(t, datos);
        if (local != null && !local.eliminado) {
          final antes = await leer(t, local.clave);
          final asignaciones = t.columnas.map((c) => '"${c.nombre}" = ?').join(', ');
          await _ejecutar(
            'UPDATE "${t.tabla}" SET $asignaciones WHERE CAST("${t.clave}" AS TEXT) = ?',
            [...valores, local.clave],
          );
          await _proyectar(t, antes, datos);
        } else {
          await _ejecutar('DELETE FROM sc_sync_diario WHERE registro = ?', [registro]);
          await _ejecutar('DELETE FROM sc_sync_identidades WHERE registro = ?', [registro]);
          final lista = t.columnas.map((c) => '"${c.nombre}"').join(', ');
          final marcas = List.filled(valores.length, '?').join(', ');
          await _ejecutar('INSERT INTO "${t.tabla}" ($lista) VALUES ($marcas)', valores);
          await _proyectar(t, null, datos);
        }
      }
      await _ejecutar(
        'UPDATE sc_sync_identidades SET compartida = ?, en_conflicto = 0 WHERE registro = ?',
        [revision, registro],
      );
      await _ejecutar(
        'INSERT INTO sc_sync_revisiones (entidad, registro, revision) VALUES (?, ?, ?) '
        'ON CONFLICT (entidad, registro) DO UPDATE SET revision = excluded.revision',
        [cambio.entidad.codigo, registro, revision],
      );
    } finally {
      await _control(null, null);
    }
    return true;
  }

  Future<void> _proyectar(
    TablaCompartida t,
    Map<String, Object?>? antes,
    Map<String, Object?>? despues,
  ) async {
    if (t.tabla == 'hydration_logs') {
      for (final dia in {antes?['date_key'], despues?['date_key']}.whereType<String>()) {
        await _ejecutar(
          'UPDATE daily_summaries SET water_consumed_ml = '
          '(SELECT coalesce(sum(volume_ml), 0) FROM hydration_logs WHERE date_key = ?) '
          'WHERE date_key = ?',
          [dia, dia],
        );
      }
    } else if (t.tabla == 'coin_ledger') {
      int cantidad(Map<String, Object?>? d) => (d?['amount'] as num?)?.toInt() ?? 0;
      final delta = cantidad(despues) - cantidad(antes);
      if (delta != 0) {
        await _ejecutar('UPDATE pet_status SET coins_balance = max(0, coins_balance + ?)', [delta]);
      }
    }
  }

  /// Cambios locales sin confirmar, con sus dependencias desconocidas para el escritorio.
  Future<List<CambioSincronizado>> pendientes({int limite = maxCambiosPorLote}) async {
    final filas = await _filas(
      'SELECT d.registro FROM sc_sync_diario d '
      'JOIN sc_sync_identidades i USING (registro) '
      'JOIN sc_sync_revisiones r USING (registro) '
      'WHERE d.origen IS NULL AND i.en_conflicto = 0 AND r.revision > i.compartida '
      'ORDER BY d.seq LIMIT ?',
      [limite],
    );
    final cambios = <CambioSincronizado>[];
    final emitidos = <String>{};
    for (final f in filas) {
      // Un registro viaja siempre con lo que necesita: si no cabe entero, va en el lote
      // siguiente. Un lote por encima del máximo lo rechaza el escritorio completo.
      final grupo = <CambioSincronizado>[];
      await _emitir(f.read<String>('registro'), grupo, emitidos, 0);
      if (cambios.isNotEmpty && cambios.length + grupo.length > limite) break;
      cambios.addAll(grupo);
    }
    return cambios;
  }

  Future<void> _emitir(
    String registro,
    List<CambioSincronizado> cambios,
    Set<String> emitidos,
    int profundidad,
  ) async {
    if (profundidad > 4 || !emitidos.add(registro)) return;
    final i = await _filas(
      'SELECT tabla, clave, eliminado, compartida FROM sc_sync_identidades WHERE registro = ?',
      [registro],
    );
    if (i.isEmpty) return;
    final t = tablaLlamada(i.single.read<String>('tabla'));
    if (t == null) return;
    final eliminado = i.single.read<int>('eliminado') == 1;
    final datos = eliminado ? null : await leer(t, i.single.read<String>('clave'));
    if (datos != null) {
      for (final col in t.referencias.keys) {
        final r = datos[col];
        if (r is String) {
          final dep = await _filas(
            'SELECT compartida FROM sc_sync_identidades WHERE registro = ?',
            [r],
          );
          if (dep.isNotEmpty && dep.single.read<int>('compartida') == 0) {
            await _emitir(r, cambios, emitidos, profundidad + 1);
          }
        }
      }
    }
    cambios.add(
      CambioSincronizado.desdeJson({
        'id': identificadorAleatorio(),
        'registro': registro,
        'entidad': t.entidad.codigo,
        'base': i.single.read<int>('compartida'),
        'operacion': datos == null ? 'eliminar' : 'guardar',
        'datos': datos,
      }),
    );
  }

  /// Aplica las respuestas del escritorio a los cambios enviados.
  Future<void> confirmar(List<CambioSincronizado> enviados, List<ResultadoDelPc> resultados) async {
    final porId = {for (final c in enviados) c.id: c};
    await _escritura(() async {
      for (final r in resultados) {
        final c = porId[r.id];
        if (c == null) continue;
        if (r.estado == 'aplicado') {
          // Si hubo otra edición local mientras viajaba, sigue pendiente sobre la base nueva.
          final igual = await _sinCambiosDesde(c);
          await _ejecutar('UPDATE sc_sync_identidades SET compartida = ? WHERE registro = ?', [
            r.revision,
            c.registro,
          ]);
          await _ejecutar(
            'INSERT INTO sc_sync_revisiones (entidad, registro, revision) VALUES (?, ?, ?) '
            'ON CONFLICT (entidad, registro) DO UPDATE SET revision = excluded.revision',
            [c.entidad.codigo, c.registro, igual ? r.revision : r.revision + 1],
          );
        } else {
          // Conflicto o rechazo: queda a la espera de la decisión en el escritorio o de otra edición.
          await _ejecutar('UPDATE sc_sync_identidades SET en_conflicto = 1 WHERE registro = ?', [
            c.registro,
          ]);
        }
      }
    });
  }

  Future<bool> _sinCambiosDesde(CambioSincronizado c) async {
    final i = await _filas(
      'SELECT tabla, clave, eliminado FROM sc_sync_identidades WHERE registro = ?',
      [c.registro],
    );
    if (i.isEmpty) return true;
    final t = tablaLlamada(i.single.read<String>('tabla'))!;
    final ahora = i.single.read<int>('eliminado') == 1
        ? null
        : await leer(t, i.single.read<String>('clave'));
    return jsonEncode(ahora) == jsonEncode(c.datos);
  }

  /// Aplica los cambios del escritorio. Una edición local aún no enviada se conserva:
  /// el escritorio decidirá cuando llegue. Devuelve cuántos registros cambiaron.
  ///
  /// [conocidos] solo se pasa durante una relectura: lo que el escritorio ha nombrado
  /// desde que empezó. En [pospuestos] quedan los que no se pudieron escribir todavía,
  /// normalmente porque su referencia llega en otra página.
  Future<int> aplicar(
    String pc,
    List<CambioSincronizado> cambios, {
    Set<String>? conocidos,
    List<CambioSincronizado>? pospuestos,
  }) async {
    var aplicados = 0;
    await _escritura(() async {
      for (final c in cambios) {
        final estado = await _filas(
          'SELECT i.compartida, i.en_conflicto, coalesce(r.revision, 0) AS revision '
          'FROM sc_sync_identidades i LEFT JOIN sc_sync_revisiones r USING (registro) '
          'WHERE i.registro = ?',
          [c.registro],
        );
        if (estado.isNotEmpty) {
          final compartida = estado.single.read<int>('compartida');
          final pendiente = estado.single.read<int>('revision') > compartida;
          final enConflicto = estado.single.read<int>('en_conflicto') == 1;
          if (conocidos != null && c.base < compartida) {
            await _contrastar(c, compartida);
            continue;
          }
          if (c.base < compartida) continue;
          if (pendiente && !enConflicto) continue;
          // En conflicto, solo una decisión del escritorio (revisión posterior) sustituye lo local.
          if (pendiente && enConflicto && c.base <= compartida) continue;
        }
        // Un registro inválido, con referencias ausentes o que la base no admite no detiene
        // el resto del lote: la próxima página volvería a fallar en el mismo punto.
        await _ejecutar('SAVEPOINT cambio');
        try {
          if (await _escribir(pc, c, c.base + 1, conocidos)) aplicados++;
          await _ejecutar('RELEASE cambio');
        } catch (e) {
          await _ejecutar('ROLLBACK TO cambio');
          await _ejecutar('RELEASE cambio');
          if (e is FalloDeSincronizacion) {
            pospuestos?.add(c);
          } else if (!_esRestriccion(e)) {
            rethrow;
          }
        }
      }
    });
    if (aplicados > 0) _db.markTablesUpdated(_db.allTables);
    return aplicados;
  }

  /// En una relectura, el escritorio nombra un registro con una revisión que aquí ya se
  /// conocía o era posterior: volvió a una copia. Si el contenido coincide se toma su
  /// revisión; si no, lo de aquí se le ofrece para que no se pierda.
  Future<void> _contrastar(CambioSincronizado c, int compartida) async {
    final t = tablaDeEntidad(c.entidad);
    final i = await _filas(
      'SELECT tabla, clave, eliminado, en_conflicto FROM sc_sync_identidades WHERE registro = ?',
      [c.registro],
    );
    if (t == null || i.single.read<String>('tabla') != t.tabla) return;
    final aqui = i.single.read<int>('eliminado') == 1
        ? null
        : await leer(t, i.single.read<String>('clave'));
    final suya = c.base + 1;
    if (_iguales(aqui, c.datos)) {
      await _ejecutar(
        'UPDATE sc_sync_identidades SET compartida = ?, en_conflicto = 0 WHERE registro = ?',
        [suya, c.registro],
      );
      await _ejecutar('UPDATE sc_sync_revisiones SET revision = ? WHERE registro = ?', [
        suya,
        c.registro,
      ]);
    } else {
      // Con la misma revisión y otro contenido hubo cambios en los dos: se ofrece sobre la
      // anterior para que el escritorio lo registre como conflicto y no lo pise.
      await _ofrecer(t.entidad.codigo, c.registro, suya < compartida ? suya : c.base);
    }
  }

  static const _claveRelectura = 'sync.pc.releer';

  /// Si hay que volver a leer todo lo del escritorio [pc] antes de enviarle nada: quedó
  /// una relectura a medias, o es otro ordenador y aquí hay historial que ya se compartió
  /// con uno anterior y que este no conoce.
  Future<bool> debeReleer(String pc) async {
    if (await _db.readUiPreference(_claveRelectura) == pc) return true;
    final f = await _filas(
      'SELECT NOT EXISTS(SELECT 1 FROM sc_sync_pares WHERE nodo = ?) '
      'AND EXISTS(SELECT 1 FROM sc_sync_identidades WHERE compartida > 0 OR en_conflicto = 1) '
      'AS releer',
      [pc],
    );
    return f.single.read<int>('releer') == 1;
  }

  /// Anota la relectura antes de empezarla: un corte a la mitad la repite desde el principio.
  Future<void> empezarRelectura(String pc) => _escritura(() async {
    await _ejecutar(
      'INSERT INTO ui_preferences (pref_key, pref_value) VALUES (?, ?) '
      'ON CONFLICT (pref_key) DO UPDATE SET pref_value = excluded.pref_value',
      [_claveRelectura, pc],
    );
    await _ejecutar('UPDATE sc_sync_pares SET cursor = 0 WHERE nodo = ?', [pc]);
  });

  /// Con todo leído, lo que el escritorio no nombró no lo tiene: se le ofrece como nuevo.
  /// Una baja de algo que no conoce no se le cuenta.
  Future<void> terminarRelectura(Set<String> conocidos) => _escritura(() async {
    final f = await _filas(
      'SELECT registro, tabla, clave, eliminado FROM sc_sync_identidades '
      'WHERE compartida > 0 OR en_conflicto = 1',
    );
    for (final fila in f) {
      final registro = fila.read<String>('registro');
      final t = tablaLlamada(fila.read<String>('tabla'));
      if (t == null || conocidos.contains(registro)) continue;
      if (fila.read<int>('eliminado') == 1) {
        await _ejecutar(
          'UPDATE sc_sync_identidades SET en_conflicto = 0, compartida = coalesce((SELECT revision '
          'FROM sc_sync_revisiones WHERE entidad = ? AND registro = ?), compartida) '
          'WHERE registro = ?',
          [t.entidad.codigo, registro, registro],
        );
      } else if (await _publicable(t, fila.read<String>('clave'))) {
        await _ofrecer(t.entidad.codigo, registro, 0);
      } else {
        await _ejecutar(
          'UPDATE sc_sync_identidades SET compartida = 0, en_conflicto = 0 WHERE registro = ?',
          [registro],
        );
      }
    }
    await _ejecutar('DELETE FROM ui_preferences WHERE pref_key = ?', [_claveRelectura]);
  });

  Future<bool> _publicable(TablaCompartida t, String clave) async {
    if (t.publicarSi == null) return true;
    final f = await _filas(
      'SELECT 1 FROM "${t.tabla}" WHERE CAST("${t.clave}" AS TEXT) = ? AND (${t.publicarSi})',
      [clave],
    );
    return f.isNotEmpty;
  }

  /// Cursor y época del escritorio conocidos por este teléfono.
  Future<({String? epoca, int cursor})> cursor(String pc) async {
    final f = await _filas('SELECT epoca, cursor FROM sc_sync_pares WHERE nodo = ?', [pc]);
    if (f.isEmpty) return (epoca: null, cursor: 0);
    return (epoca: f.single.readNullable<String>('epoca'), cursor: f.single.read<int>('cursor'));
  }

  Future<void> guardarCursor(String pc, String epoca, int cursor, String instante) => _escritura(
    () => _ejecutar(
      'INSERT INTO sc_sync_pares (nodo, epoca, cursor, ultima) VALUES (?, ?, ?, ?) '
      'ON CONFLICT (nodo) DO UPDATE SET epoca = excluded.epoca, cursor = excluded.cursor, '
      'ultima = excluded.ultima',
      [pc, epoca, cursor, instante],
    ),
  );

  /// Lo que está «En revisión»: cada registro de este teléfono que el escritorio
  /// no aceptó porque allí cambió también, con sus datos tal como están aquí.
  /// Cota: 50.
  Future<List<({String registro, String entidad, Map<String, Object?>? datos})>>
  enRevision() async {
    final f = await _filas(
      'SELECT registro, tabla, clave, eliminado FROM sc_sync_identidades '
      'WHERE en_conflicto = 1 ORDER BY rowid LIMIT 50',
    );
    final salida = <({String registro, String entidad, Map<String, Object?>? datos})>[];
    for (final fila in f) {
      final t = tablaLlamada(fila.read<String>('tabla'));
      if (t == null) continue;
      final borrado = fila.read<int>('eliminado') == 1;
      Map<String, Object?>? datos;
      try {
        datos = borrado ? null : await leer(t, fila.read<String>('clave'));
      } on FalloDeSincronizacion {
        datos = null;
      }
      salida.add((
        registro: fila.read<String>('registro'),
        entidad: t.entidad.codigo,
        datos: datos,
      ));
    }
    return salida;
  }

  /// Renuncia al cambio de este teléfono y se queda con la versión del escritorio:
  /// el registro deja de estar pendiente y la próxima sincronización vuelve a pedir
  /// todo el diario del escritorio, que trae su versión. La otra opción, conservar la
  /// del teléfono, se decide en el escritorio («Cambios por revisar»).
  Future<void> usarLaDelEquipo(String registro) => _escritura(() async {
    // Lo que nunca llegó a compartirse no tiene revisión a la que volver.
    await _ejecutar(
      'DELETE FROM sc_sync_revisiones WHERE registro = ? AND EXISTS(SELECT 1 '
      'FROM sc_sync_identidades WHERE registro = ? AND compartida = 0)',
      [registro, registro],
    );
    await _ejecutar(
      'UPDATE sc_sync_revisiones SET revision = (SELECT compartida FROM sc_sync_identidades '
      'WHERE registro = ?) WHERE registro = ?',
      [registro, registro],
    );
    await _ejecutar('UPDATE sc_sync_identidades SET en_conflicto = 0 WHERE registro = ?', [
      registro,
    ]);
    await _ejecutar('UPDATE sc_sync_pares SET cursor = 0');
    // El escritorio también guarda el conflicto: se le avisa en la próxima sincronización.
    final cola = await _resoluciones();
    if (!cola.contains(registro)) {
      await _guardarResoluciones([...cola, registro]);
    }
  });

  static const _claveResoluciones = 'sync.pc.resoluciones';

  Future<List<String>> _resoluciones() async {
    final f = await _filas('SELECT pref_value FROM ui_preferences WHERE pref_key = ?', [
      _claveResoluciones,
    ]);
    if (f.isEmpty) return const [];
    try {
      final v = jsonDecode(f.single.read<String>('pref_value'));
      if (v is! List) return const [];
      return [
        for (final x in v)
          if (x is String && x.length == 32) x,
      ];
    } on FormatException {
      return const [];
    }
  }

  Future<void> _guardarResoluciones(List<String> cola) => _ejecutar(
    'INSERT INTO ui_preferences (pref_key, pref_value) VALUES (?, ?) '
    'ON CONFLICT (pref_key) DO UPDATE SET pref_value = excluded.pref_value',
    [_claveResoluciones, jsonEncode(cola)],
  );

  /// Registros en los que este teléfono eligió la versión del escritorio y que el
  /// escritorio aún no confirmó. Como mucho un lote.
  Future<List<String>> resolucionesPendientes() async =>
      (await _resoluciones()).take(maxCambiosPorLote).toList();

  /// Retira de la cola los avisos que el escritorio ya confirmó.
  Future<void> retirarResoluciones(Iterable<String> confirmadas) => _escritura(() async {
    final quitar = confirmadas.toSet();
    await _guardarResoluciones([
      for (final r in await _resoluciones())
        if (!quitar.contains(r)) r,
    ]);
  });

  /// Resumen para la pantalla de conexión.
  Future<({int pendientes, int enRevision, String? ultima})> resumen() async {
    final f = await _filas(
      'SELECT '
      '(SELECT count(*) FROM sc_sync_diario d JOIN sc_sync_identidades i USING (registro) '
      ' JOIN sc_sync_revisiones r USING (registro) '
      ' WHERE d.origen IS NULL AND i.en_conflicto = 0 AND r.revision > i.compartida) AS pendientes, '
      '(SELECT count(*) FROM sc_sync_identidades WHERE en_conflicto = 1) AS en_revision, '
      '(SELECT max(ultima) FROM sc_sync_pares) AS ultima',
    );
    final r = f.single;
    return (
      pendientes: r.read<int>('pendientes'),
      enRevision: r.read<int>('en_revision'),
      ultima: r.readNullable<String>('ultima'),
    );
  }
}
