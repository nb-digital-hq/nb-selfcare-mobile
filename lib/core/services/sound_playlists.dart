import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';

/// Una playlist de NB Sound Mobile: solo nombre y recuento, nunca las canciones.
class PlaylistSound {
  const PlaylistSound({required this.id, required this.nombre, required this.canciones});
  final String id;
  final String nombre;
  final int canciones;
}

/// Resultado de pedir las playlists a NB Sound Mobile.
enum EstadoSound { ausente, apagado, sinPermiso, listo }

/// Playlists de NB Sound Mobile para rutinas y respiración (contrato estable v1 de su
/// proveedor `com.nbsound.nb_sound_mobile.suite`). Es opt-in en las dos apps: aquí con
/// [preferencia] y allí con «Compartir playlists con apps de la suite».
class SoundPlaylists {
  SoundPlaylists(this._db, {MethodChannel? canal})
    : _canal = canal ?? const MethodChannel('com.nb.selfcare/suite');

  static const String preferencia = 'suite_playlists_sound';
  static final RegExp _id = RegExp(r'^(pc|local):\d{1,18}$');
  final AppDatabase _db;
  final MethodChannel _canal;

  Future<bool> activo() async => await _db.readUiPreference(preferencia) == 'true';
  Future<void> fijar(bool si) => _db.writeUiPreference(preferencia, si ? 'true' : 'false');

  /// Interpreta la respuesta del proveedor; descarta lo que no siga el contrato.
  static (EstadoSound, List<PlaylistSound>) interpretar(Map<Object?, Object?>? r) {
    final Object? error = r?['error'];
    if (r == null || error == 'SUITE_ABSENT') return (EstadoSound.ausente, const <PlaylistSound>[]);
    if (error == 'SUITE_APPS_OFF') return (EstadoSound.apagado, const <PlaylistSound>[]);
    if (error != null) return (EstadoSound.sinPermiso, const <PlaylistSound>[]);
    final Object? lista = jsonDecode(r['json'] as String? ?? '[]');
    final List<PlaylistSound> salida = <PlaylistSound>[
      if (lista is List)
        for (final Object? e in lista)
          if (e is Map &&
              e['id'] is String &&
              _id.hasMatch(e['id'] as String) &&
              e['nombre'] is String)
            PlaylistSound(
              id: e['id'] as String,
              nombre: String.fromCharCodes((e['nombre'] as String).runes.take(80)),
              canciones: e['canciones'] is int ? e['canciones'] as int : 0,
            ),
    ];
    return (EstadoSound.listo, salida.take(400).toList());
  }

  Future<(EstadoSound, List<PlaylistSound>)> playlists() async {
    if (!Platform.isAndroid) return (EstadoSound.ausente, const <PlaylistSound>[]);
    try {
      return interpretar(await _canal.invokeMapMethod<Object?, Object?>('soundPlaylists'));
    } on PlatformException {
      return (EstadoSound.ausente, const <PlaylistSound>[]);
    }
  }

  /// Abre NB Sound y reproduce la playlist. `false` si NB Sound no la aceptó.
  Future<bool> reproducir(String id) async {
    if (!_id.hasMatch(id) || !Platform.isAndroid) return false;
    try {
      final Map<Object?, Object?>? r = await _canal.invokeMapMethod<Object?, Object?>(
        'soundReproducir',
        <String, String>{'id': id},
      );
      return r != null && r['error'] == null;
    } on PlatformException {
      return false;
    }
  }
}

final soundPlaylistsProvider = Provider<SoundPlaylists>(
  (ref) => SoundPlaylists(ref.watch(appDatabaseProvider)),
);
