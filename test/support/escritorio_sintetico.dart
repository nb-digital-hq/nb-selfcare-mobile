import 'dart:convert';

import 'package:nb_selfcare/core/database/sincronizacion/motor.dart';
import 'package:nb_selfcare/core/network/sincronizacion/cliente.dart';
import 'package:nb_selfcare/core/network/sincronizacion/credenciales.dart';
import 'package:nb_selfcare/core/network/sincronizacion/sincronizador.dart';
import 'package:nb_selfcare/core/sync/contrato.dart';

/// Almacén seguro en memoria con un ordenador ya emparejado.
class AlmacenEmparejado implements AlmacenSeguroDeEnlace {
  AlmacenEmparejado({required String nodoPc, String? telefono}) {
    emparejar(nodoPc, telefono: telefono);
  }
  late String valor;

  void emparejar(String nodoPc, {String? telefono}) => valor = jsonEncode({
    'version': 1,
    'nodo': telefono ?? 'a' * 32,
    'pc': {
      'host': '192.168.1.4',
      'puerto': 43127,
      'huella': base64.encode(List<int>.filled(32, 7)),
      'nodo': nodoPc,
      'credencial': 'A' * 43,
    },
  });
  @override
  Future<String?> leer() async => valor;
  @override
  Future<void> escribir(String valor) async => this.valor = valor;
}

class FilaDelEscritorio {
  FilaDelEscritorio(this.seq, this.entidad, this.revision, this.datos, this.origen);
  final int seq;
  final String entidad;
  final int revision;
  final Map<String, Object?>? datos;
  final String? origen;
}

/// Escritorio en memoria con las reglas de `sincronizacion::servicio` y `recepcion` del
/// escritorio real: revisiones por registro, conflicto si la base no coincide (salvo que la
/// última escritura fuera del mismo teléfono), diario paginado sin eco y época.
class EscritorioSintetico implements CanalDeSincronizacion {
  @override
  Future<Map<String, Object?>> acompanar({
    required String nodo,
    required String credencial,
    required Map<String, Object?> peticion,
  }) async => throw const FalloDeEnlace('UNSUPPORTED');

  EscritorioSintetico({required this.epoca, this.limite = maxCambiosPorLote});
  String epoca;
  final int limite;
  final filas = <String, FilaDelEscritorio>{};
  final lotes = <List<Map<String, Object?>>>[];
  final conflictos = <String>[];
  var peticiones = 0;
  var _seq = 0;

  /// Si se fija, la petición con ese número falla como un corte de red.
  int? cortarEnPeticion;

  void poner(
    String registro,
    String entidad,
    Map<String, Object?>? datos, {
    String? origen,
    int? revision,
  }) {
    final previa = filas.remove(registro);
    filas[registro] = FilaDelEscritorio(
      ++_seq,
      entidad,
      revision ?? (previa?.revision ?? 0) + 1,
      datos,
      origen,
    );
  }

  Iterable<FilaDelEscritorio> de(String entidad) => filas.values.where((f) => f.entidad == entidad);

  @override
  Future<Map<String, Object?>> sincronizar({
    required String nodo,
    required String credencial,
    required Map<String, Object?> peticion,
  }) async {
    if (++peticiones == cortarEnPeticion) throw const FalloDeEnlace('NETWORK_FAILURE');
    final conocida = peticion['epoca'];
    final reiniciar = conocida != null && conocida != epoca;
    final resultados = <Map<String, Object?>>[];
    final lote = peticion['lote'] as Map<String, Object?>?;
    if (lote != null) {
      final cambios = (lote['cambios']! as List).cast<Map<String, Object?>>();
      if (cambios.length > maxCambiosPorLote) throw const FalloDeEnlace('INVALID_INPUT');
      lotes.add(cambios);
      if (!reiniciar) {
        for (final c in cambios) {
          final registro = c['registro']! as String;
          final revision = filas[registro]?.revision ?? 0;
          var base = c['base']! as int;
          if (base < revision && filas[registro]!.origen == nodo) base = revision;
          if (base != revision) {
            conflictos.add(registro);
            resultados.add({'id': c['id'], 'estado': 'conflicto', 'revision': revision});
          } else {
            poner(
              registro,
              c['entidad']! as String,
              (c['datos'] as Map?)?.cast<String, Object?>(),
              origen: nodo,
            );
            resultados.add({'id': c['id'], 'estado': 'aplicado', 'revision': revision + 1});
          }
        }
      }
    }
    final cursor = reiniciar ? 0 : peticion['cursor']! as int;
    final siguientes =
        filas.entries.where((e) => e.value.seq > cursor && e.value.origen != nodo).toList()
          ..sort((a, b) => a.value.seq.compareTo(b.value.seq));
    final pagina = siguientes.take(limite).toList();
    return {
      'version': versionSincronizacion,
      'epoca': epoca,
      'reiniciar': reiniciar,
      'resultados': resultados,
      'cambios': [
        for (final e in pagina)
          {
            'id': identificadorAleatorio(),
            'registro': e.key,
            'entidad': e.value.entidad,
            'base': e.value.revision - 1,
            'operacion': e.value.datos == null ? 'eliminar' : 'guardar',
            'datos': e.value.datos,
          },
      ],
      'cursor': pagina.isEmpty ? cursor : pagina.last.value.seq,
      'mas': siguientes.length > limite,
    };
  }

  @override
  Future<List<String>> avisarResoluciones({
    required String nodo,
    required String credencial,
    required List<String> registros,
  }) async => registros;

  @override
  void cerrar() {}
}
