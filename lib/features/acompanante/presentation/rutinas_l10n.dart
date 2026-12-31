import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../domain/rutina.dart';

/// Nombre y descripción visibles de una rutina (las incluidas están traducidas).
String nombreRutina(AppLocalizations l, Rutina r) => switch (r.plantilla) {
  'primeros' => l.rutinaPrimeros,
  'mancuernas' => l.rutinaMancuernas,
  'movilidad' => l.rutinaMovilidad,
  'activar' => l.rutinaActivar,
  _ => r.nombre,
};

String? notaRutina(AppLocalizations l, Rutina r) => switch (r.plantilla) {
  'primeros' => l.rutinaPrimerosNota,
  'mancuernas' => l.rutinaMancuernasNota,
  'movilidad' => l.rutinaMovilidadNota,
  'activar' => l.rutinaActivarNota,
  _ => null,
};

/// «lunes», «Monday»: el día [dia] de la semana (1 = lunes).
String nombreDia(AppLocalizations l, int dia, {bool corto = false}) {
  // El 5 de enero de 2026 fue lunes.
  final DateTime d = DateTime(2026, 1, 4 + dia);
  final String s = (corto ? DateFormat.E(l.localeName) : DateFormat.EEEE(l.localeName)).format(d);
  final String limpio = corto ? s.replaceAll('.', '') : s;
  return limpio.isEmpty ? limpio : limpio[0].toUpperCase() + limpio.substring(1);
}

String cantidadDeSerie(AppLocalizations l, int cantidad, {required bool porTiempo}) =>
    porTiempo ? l.rutinaSegundos(cantidad) : l.rutinaRepeticiones(cantidad);
