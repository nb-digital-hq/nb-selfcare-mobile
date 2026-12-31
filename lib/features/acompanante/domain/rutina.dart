import 'dart:math' as math;

import 'compra.dart';

/// Un ejercicio con sus series dentro de un día de la semana.
class BloqueRutina {
  const BloqueRutina({
    required this.ejercicio,
    required this.dia,
    required this.series,
    required this.cantidad,
    required this.descansoS,
  });

  factory BloqueRutina.desdeJson(Map<String, Object?> j) => BloqueRutina(
    ejercicio: textoAcotado(j['ejercicio']),
    dia: enteroEntre(j['dia'], 1, 7),
    series: enteroEntre(j['series'], 1, 20),
    cantidad: enteroEntre(j['repeticiones'], 1, 255),
    descansoS: enteroEntre(j['descansoS'], 0, 3600),
  );

  final String ejercicio;

  /// 1 = lunes … 7 = domingo.
  final int dia;
  final int series;

  /// Repeticiones, o segundos en lo que se sostiene.
  final int cantidad;
  final int descansoS;
}

class EjercicioRutina {
  const EjercicioRutina(this.nombre, {required this.porTiempo});

  factory EjercicioRutina.desdeJson(Map<String, Object?> j) =>
      EjercicioRutina(NombreTrilingue.desdeJson(j['nombre']), porTiempo: j['porTiempo'] == true);

  final NombreTrilingue nombre;
  final bool porTiempo;
}

Map<String, EjercicioRutina> ejerciciosDesdeJson(Object? v) {
  if (v is! Map<String, Object?> || v.length > 1000) throw const FormatException('ejercicios');
  return <String, EjercicioRutina>{
    for (final MapEntry<String, Object?> e in v.entries)
      e.key: EjercicioRutina.desdeJson(
        e.value is Map<String, Object?>
            ? e.value! as Map<String, Object?>
            : throw const FormatException('ejercicio'),
      ),
  };
}

/// Una rutina semanal: del ordenador (con su nombre) o de las incluidas (con su clave).
class Rutina {
  const Rutina({required this.nombre, required this.bloques, this.plantilla});

  factory Rutina.desdeJson(Map<String, Object?> j) => Rutina(
    nombre: textoAcotado(j['nombre']),
    bloques: listaDe(j['bloques'], 60, BloqueRutina.desdeJson),
  );

  final String nombre;
  final List<BloqueRutina> bloques;

  /// Clave de la rutina incluida, o `null` si viene del ordenador.
  final String? plantilla;

  /// Los días con ejercicios, en orden.
  List<int> get dias => (<int>{for (final BloqueRutina b in bloques) b.dia}.toList()..sort());

  List<BloqueRutina> del(int dia) =>
      bloques.where((BloqueRutina b) => b.dia == dia).toList(growable: false);

  /// Hoy si tiene ejercicios; si no, el siguiente día de la semana que los tenga.
  int? diaQueToca(int hoy) {
    final List<int> d = dias;
    if (d.isEmpty) return null;
    return d.firstWhere((int x) => x >= hoy, orElse: () => d.first);
  }

  /// Minutos aproximados de un día: tres segundos por repetición más los descansos.
  int minutos(int dia, Map<String, EjercicioRutina> ejercicios) {
    int segundos = 0;
    for (final PasoRutina p in pasosDeRutina(del(dia), ejercicios)) {
      segundos += switch (p) {
        PasoSerie(:final int cantidad, :final bool porTiempo) =>
          porTiempo ? cantidad : cantidad * 3,
        PasoDescanso(segundos: final int s) => s,
      };
    }
    return math.max(1, (segundos / 60).round());
  }
}

sealed class PasoRutina {
  const PasoRutina();
}

class PasoSerie extends PasoRutina {
  const PasoSerie({
    required this.ejercicio,
    required this.serie,
    required this.series,
    required this.cantidad,
    required this.porTiempo,
  });

  final String ejercicio;
  final int serie;
  final int series;
  final int cantidad;
  final bool porTiempo;
}

class PasoDescanso extends PasoRutina {
  const PasoDescanso(this.segundos);

  final int segundos;
}

/// Un día convertido en lo que hay que ir haciendo. Las mismas reglas que el escritorio
/// (`core/sesiones/rutina.ts`): tras la última serie no hay descanso.
List<PasoRutina> pasosDeRutina(
  List<BloqueRutina> bloques,
  Map<String, EjercicioRutina> ejercicios,
) {
  final List<PasoRutina> pasos = <PasoRutina>[];
  for (final BloqueRutina b in bloques) {
    for (int serie = 1; serie <= b.series; serie++) {
      pasos.add(
        PasoSerie(
          ejercicio: b.ejercicio,
          serie: serie,
          series: b.series,
          cantidad: b.cantidad,
          porTiempo: ejercicios[b.ejercicio]?.porTiempo ?? false,
        ),
      );
      if (b.descansoS > 0) pasos.add(PasoDescanso(b.descansoS));
    }
  }
  if (pasos.isNotEmpty && pasos.last is PasoDescanso) pasos.removeLast();
  return pasos;
}
