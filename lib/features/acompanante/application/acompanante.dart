import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/clock/clock.dart';
import '../../../core/database/app_database.dart';
import '../../../shared/utils/date_time_extensions.dart';
import '../domain/compra.dart';
import '../domain/rutina.dart';

/// Lo que el teléfono lleva consigo del ordenador: la compra y las rutinas.
class EstadoAcompanante {
  const EstadoAcompanante({
    this.compras = const <CompraSemana>[],
    this.marcas = const <String, bool>{},
    this.propios = const <ProductoPropio>[],
    this.rutinas = const <Rutina>[],
    this.ejercicios = const <String, EjercicioRutina>{},
  });

  /// Lo último que entregó el ordenador, ya con las casillas marcadas aquí.
  final List<CompraSemana> compras;

  /// Casillas que el ordenador aún no conoce: `semana|clave` → marcada.
  final Map<String, bool> marcas;
  final List<ProductoPropio> propios;
  final List<Rutina> rutinas;
  final Map<String, EjercicioRutina> ejercicios;

  EstadoAcompanante copiar({
    List<CompraSemana>? compras,
    Map<String, bool>? marcas,
    List<ProductoPropio>? propios,
    List<Rutina>? rutinas,
    Map<String, EjercicioRutina>? ejercicios,
  }) => EstadoAcompanante(
    compras: compras ?? this.compras,
    marcas: marcas ?? this.marcas,
    propios: propios ?? this.propios,
    rutinas: rutinas ?? this.rutinas,
    ejercicios: ejercicios ?? this.ejercicios,
  );
}

/// La compra y las rutinas funcionan sin red: se guardan aquí y las casillas esperan a la
/// siguiente vez que el ordenador esté a mano.
class Acompanante extends Notifier<EstadoAcompanante> {
  static const String _clavePc = 'acompanante.pc';
  static const String _claveMarcas = 'acompanante.marcas';
  static const String _clavePropios = 'acompanante.propios';
  static const int maxPropios = 200;
  static const int versionDelContrato = 1;

  String? _guardadoPc;
  Future<void> _carga = Future<void>.value();

  AppDatabase get _db => ref.read(appDatabaseProvider);

  /// Termina cuando lo guardado ya está en el estado.
  Future<void> get listo => _carga;

  @override
  EstadoAcompanante build() {
    _carga = _cargar();
    return const EstadoAcompanante();
  }

  Future<void> _cargar() async {
    try {
      final String? pc = await _db.readUiPreference(_clavePc);
      final Object? marcas = jsonDecode(await _db.readUiPreference(_claveMarcas) ?? '{}');
      final Object? propios = jsonDecode(await _db.readUiPreference(_clavePropios) ?? '[]');
      EstadoAcompanante leido = EstadoAcompanante(
        marcas: <String, bool>{
          if (marcas is Map<String, Object?>)
            for (final MapEntry<String, Object?> e in marcas.entries) e.key: e.value == true,
        },
        propios: listaDe(propios, maxPropios, ProductoPropio.desdeJson),
      );
      if (pc != null) {
        leido = _conEntrega(leido, jsonDecode(pc) as Map<String, Object?>);
        _guardadoPc = pc;
      }
      state = leido;
    } on Object {
      // Sin nada legible se empieza vacío; el ordenador lo vuelve a entregar.
    }
  }

  /// Aplica una entrega del ordenador. Las casillas pendientes de aquí mandan, y las
  /// semanas ya pasadas no se muestran.
  EstadoAcompanante _conEntrega(EstadoAcompanante previo, Map<String, Object?> json) {
    if (json['version'] != versionDelContrato) throw const FormatException('version');
    final DateTime hoy = ref.read(clockProvider).now();
    final String lunes = DateTime(hoy.year, hoy.month, hoy.day - hoy.weekday + 1).dateKey;
    return previo.copiar(
      compras: <CompraSemana>[
        for (final CompraSemana s in listaDe(json['compras'], 8, CompraSemana.desdeJson))
          if (s.semana.compareTo(lunes) >= 0)
            CompraSemana(s.semana, <ProductoCompra>[
              for (final ProductoCompra p in s.productos)
                p.conMarca(comprado: previo.marcas['${s.semana}|${p.clave}'] ?? p.comprado),
            ]),
      ],
      rutinas: listaDe(json['rutinas'], 60, Rutina.desdeJson),
      ejercicios: ejerciciosDesdeJson(json['ejercicios']),
    );
  }

  Future<void> marcar(String semana, String clave, {required bool comprado}) async {
    state = state.copiar(
      marcas: <String, bool>{...state.marcas, '$semana|$clave': comprado},
      compras: <CompraSemana>[
        for (final CompraSemana s in state.compras)
          if (s.semana != semana)
            s
          else
            CompraSemana(s.semana, <ProductoCompra>[
              for (final ProductoCompra p in s.productos)
                p.clave == clave ? p.conMarca(comprado: comprado) : p,
            ]),
      ],
    );
    await _guardarMarcas();
  }

  /// `false` si está vacío, ya está en la lista o no caben más.
  Future<bool> anadir(String texto) async {
    final String t = texto.trim();
    if (t.isEmpty ||
        t.length > 80 ||
        state.propios.length >= maxPropios ||
        state.propios.any((ProductoPropio p) => p.texto.toLowerCase() == t.toLowerCase())) {
      return false;
    }
    await _propios(<ProductoPropio>[...state.propios, ProductoPropio(t)]);
    return true;
  }

  Future<void> marcarPropio(String texto, {required bool comprado}) => _propios(<ProductoPropio>[
    for (final ProductoPropio p in state.propios)
      p.texto == texto ? ProductoPropio(p.texto, comprado: comprado) : p,
  ]);

  Future<void> quitarPropio(String texto) =>
      _propios(state.propios.where((ProductoPropio p) => p.texto != texto).toList(growable: false));

  Future<void> quitarPropiosComprados() =>
      _propios(state.propios.where((ProductoPropio p) => !p.comprado).toList(growable: false));

  /// Vuelve a poner la lista propia como estaba («Deshacer»).
  Future<void> restaurarPropios(List<ProductoPropio> lista) => _propios(lista);

  Future<void> _propios(List<ProductoPropio> lista) async {
    state = state.copiar(propios: lista);
    await _db.writeUiPreference(
      _clavePropios,
      jsonEncode(<Object?>[for (final ProductoPropio p in lista) p.aJson()]),
    );
  }

  Future<void> _guardarMarcas() => _db.writeUiPreference(_claveMarcas, jsonEncode(state.marcas));

  /// Entrega las casillas al ordenador con [pedir] y guarda lo que devuelva. Solo escribe
  /// si algo cambió: cada escritura despierta la sincronización automática.
  Future<void> intercambiar(
    Future<Map<String, Object?>> Function(Map<String, Object?> peticion) pedir,
  ) async {
    await _carga;
    final Map<String, bool> enviadas = Map<String, bool>.of(state.marcas);
    final Map<String, Object?> json = await pedir(<String, Object?>{
      'version': versionDelContrato,
      'marcas': <Object?>[
        for (final MapEntry<String, bool> e in enviadas.entries.take(400))
          <String, Object?>{
            'semana': e.key.substring(0, e.key.indexOf('|')),
            'clave': e.key.substring(e.key.indexOf('|') + 1),
            'comprado': e.value,
          },
      ],
    });
    // Lo que se marcó mientras tanto sigue pendiente para la próxima vez.
    final Map<String, bool> pendientes = <String, bool>{
      for (final MapEntry<String, bool> e in state.marcas.entries)
        if (enviadas[e.key] != e.value) e.key: e.value,
    };
    final EstadoAcompanante nuevo = _conEntrega(state.copiar(marcas: pendientes), json);
    state = nuevo;
    if (enviadas.isNotEmpty) await _guardarMarcas();
    final String texto = jsonEncode(<String, Object?>{
      for (final String k in const <String>['version', 'compras', 'rutinas', 'ejercicios'])
        k: json[k],
    });
    if (texto != _guardadoPc) {
      await _db.writeUiPreference(_clavePc, texto);
      _guardadoPc = texto;
    }
  }
}

final NotifierProvider<Acompanante, EstadoAcompanante> acompananteProvider =
    NotifierProvider<Acompanante, EstadoAcompanante>(Acompanante.new);
