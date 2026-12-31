import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/compra.dart';
import '../domain/rutina.dart';

/// Un movimiento que la figura sabe enseñar: las articulaciones en varios instantes, de la
/// postura de partida a la de llegada.
class Movimiento {
  const Movimiento({required this.quieto, required this.objeto, required this.instantes});

  /// Se mantiene en lugar de repetirse.
  final bool quieto;

  /// `mancuernas`, `barraFija`, `banco`, `silla` o `null`.
  final String? objeto;
  final List<List<double>> instantes;

  /// Las articulaciones a mitad de camino [t], de 0 a 1.
  List<double> en(double t) {
    final double x = t.clamp(0.0, 1.0) * (instantes.length - 1);
    final int i = math.min(x.floor(), instantes.length - 2);
    final double f = x - i;
    final List<double> a = instantes[i];
    final List<double> b = instantes[i + 1];
    return <double>[for (int k = 0; k < a.length; k++) a[k] + (b[k] - a[k]) * f];
  }
}

/// Lo que la app trae de fábrica: movimientos, ejercicios traducidos y rutinas listas. Lo
/// genera el escritorio (`scripts/exportar-movimientos.mjs`): no se edita a mano.
class CatalogoMovimientos {
  const CatalogoMovimientos({
    required this.movimientos,
    required this.figuras,
    required this.ejercicios,
    required this.plantillas,
  });

  factory CatalogoMovimientos.desdeJson(Map<String, Object?> j) => CatalogoMovimientos(
    movimientos: <String, Movimiento>{
      for (final MapEntry<String, Object?> e in (j['movimientos']! as Map<String, Object?>).entries)
        e.key: _movimiento(e.value! as Map<String, Object?>),
    },
    figuras: (j['figuras']! as Map<String, Object?>).cast<String, String>(),
    ejercicios: ejerciciosDesdeJson(j['ejercicios']),
    plantillas: <Rutina>[
      for (final MapEntry<String, Object?> e in (j['plantillas']! as Map<String, Object?>).entries)
        Rutina(
          nombre: e.key,
          plantilla: e.key,
          bloques: listaDe(e.value, 60, BloqueRutina.desdeJson),
        ),
    ],
  );

  static Movimiento _movimiento(Map<String, Object?> m) => Movimiento(
    quieto: m['quieto'] == true,
    objeto: m['objeto'] as String?,
    instantes: <List<double>>[
      for (final Object? i in m['instantes']! as List<Object?>)
        <double>[for (final Object? v in i! as List<Object?>) (v! as num).toDouble()],
    ],
  );

  final Map<String, Movimiento> movimientos;
  final Map<String, String> figuras;
  final Map<String, EjercicioRutina> ejercicios;
  final List<Rutina> plantillas;

  /// El movimiento que enseña un ejercicio, o `null` si no hay uno seguro: una postura
  /// equivocada es peor que ninguna.
  Movimiento? de(String ejercicio) => movimientos[figuras[ejercicio]];
}

final FutureProvider<CatalogoMovimientos> movimientosProvider = FutureProvider<CatalogoMovimientos>(
  (Ref ref) async => CatalogoMovimientos.desdeJson(
    jsonDecode(await rootBundle.loadString('assets/data/movimientos.json')) as Map<String, Object?>,
  ),
);
