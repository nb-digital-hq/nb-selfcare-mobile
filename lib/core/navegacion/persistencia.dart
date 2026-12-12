import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../database/app_database.dart';

/// Lo que la navegación recuerda entre sesiones: la última pestaña principal y
/// hasta dónde se desplazó cada pantalla. Vive en `ui_preferences` de este
/// teléfono; se lee una vez al arrancar y se escribe con calma al cambiar.
class MemoriaDeNavegacion {
  MemoriaDeNavegacion._();

  static const String claveRama = 'ultima_rama';
  static const String claveDesplazamientos = 'desplazamientos';
  static const Set<String> ramas = <String>{'/hoy', '/comer', '/cuerpo', '/cuidado', '/nibi'};

  static AppDatabase? _db;
  static String? _rama;
  static final Map<String, double> _desplazamientos = <String, double>{};
  static Timer? _escritura;

  /// La pestaña con la que abrir: la última que se usó, o Hoy.
  static String get ramaInicial => _rama ?? '/hoy';

  static Future<void> cargar(AppDatabase db) async {
    _db = db;
    try {
      final String? rama = await db.readUiPreference(claveRama);
      if (rama != null && ramas.contains(rama)) _rama = rama;
      final Object? guardado = jsonDecode(await db.readUiPreference(claveDesplazamientos) ?? '{}');
      if (guardado is Map<String, Object?>) {
        for (final MapEntry<String, Object?> e in guardado.entries.take(40)) {
          final Object? v = e.value;
          if (v is num && v.isFinite && v >= 0) _desplazamientos[e.key] = v.toDouble();
        }
      }
    } on Object {
      // Sin preferencias legibles se abre como de fábrica.
    }
  }

  static void recordarRama(String ruta) {
    if (!ramas.contains(ruta) || ruta == _rama) return;
    _rama = ruta;
    unawaited(_db?.writeUiPreference(claveRama, ruta));
  }

  /// Sin [cargar] (pruebas de widgets) no se recuerda nada.
  static double desplazamiento(String clave) => _db == null ? 0 : _desplazamientos[clave] ?? 0;

  static void recordarDesplazamiento(String clave, double valor) {
    if (_db == null) return;
    _desplazamientos[clave] = valor < 0 ? 0 : valor;
    _escritura?.cancel();
    _escritura = Timer(const Duration(milliseconds: 600), () {
      unawaited(_db?.writeUiPreference(claveDesplazamientos, jsonEncode(_desplazamientos)));
    });
  }
}

/// Envuelve la lista principal de una pantalla para que vuelva a donde se dejó,
/// también tras cerrar la app. El contenido suele llegar después del primer
/// fotograma: se reintenta mientras crece, hasta que la persona desplaza por su
/// cuenta o pasan dos segundos.
class ScrollPersistido extends StatefulWidget {
  const ScrollPersistido({required this.clave, required this.builder, super.key});

  final String clave;
  final Widget Function(BuildContext context, ScrollController controller) builder;

  @override
  State<ScrollPersistido> createState() => _ScrollPersistidoState();
}

class _ScrollPersistidoState extends State<ScrollPersistido> {
  late final double _objetivo = MemoriaDeNavegacion.desplazamiento(widget.clave);
  late final ScrollController _controller = ScrollController(initialScrollOffset: _objetivo);
  final Stopwatch _reloj = Stopwatch()..start();
  bool _restaurando = true;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (!_restaurando) {
        MemoriaDeNavegacion.recordarDesplazamiento(widget.clave, _controller.offset);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _alCambiar(Notification n) {
    if (n is UserScrollNotification) _restaurando = false;
    if (_restaurando && n is ScrollMetricsNotification && _controller.hasClients) {
      if (_reloj.elapsedMilliseconds > 2000 || _objetivo <= 0) {
        _restaurando = false;
      } else if (n.metrics.maxScrollExtent >= _objetivo) {
        if ((_controller.offset - _objetivo).abs() > 1) _controller.jumpTo(_objetivo);
        _restaurando = false;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
    onNotification: _alCambiar,
    child: widget.builder(context, _controller),
  );
}
