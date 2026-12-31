import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/services/sound_playlists.dart';

void main() {
  test('sin NB Sound o sin permiso no hay playlists', () {
    expect(SoundPlaylists.interpretar(null).$1, EstadoSound.ausente);
    expect(
      SoundPlaylists.interpretar(<String, String>{'error': 'SUITE_ABSENT'}).$1,
      EstadoSound.ausente,
    );
    expect(
      SoundPlaylists.interpretar(<String, String>{'error': 'SUITE_APPS_OFF'}).$1,
      EstadoSound.apagado,
    );
    expect(
      SoundPlaylists.interpretar(<String, String>{'error': 'SUITE_FORBIDDEN'}).$1,
      EstadoSound.sinPermiso,
    );
  });

  test('solo se aceptan entradas del contrato v1', () {
    final (EstadoSound e, List<PlaylistSound> l) = SoundPlaylists.interpretar(<String, String>{
      'json':
          '[{"id":"pc:1","nombre":"Correr","canciones":12},{"id":"x:2","nombre":"Mal"},'
          '{"id":"local:3","nombre":"Calma","canciones":"?","extra":true}]',
    });
    expect(e, EstadoSound.listo);
    expect(l.map((PlaylistSound p) => p.id), <String>['pc:1', 'local:3']);
    expect(l.last.canciones, 0);
  });
}
