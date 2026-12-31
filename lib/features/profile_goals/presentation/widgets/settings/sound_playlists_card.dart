import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/services/sound_playlists.dart';
import '../../../../../shared/theme/sc_colors.dart';
import '../../../../../shared/theme/sc_tokens.dart';
import '../../../../../shared/widgets/health_card.dart';

/// Playlists de NB Sound Mobile para rutinas y respiración (opt-in, apagado de fábrica).
/// Si NB Sound no está instalado, el interruptor queda deshabilitado con la explicación.
class SoundPlaylistsCard extends ConsumerStatefulWidget {
  const SoundPlaylistsCard({super.key});

  @override
  ConsumerState<SoundPlaylistsCard> createState() => _SoundPlaylistsCardState();
}

class _SoundPlaylistsCardState extends ConsumerState<SoundPlaylistsCard> {
  bool _activo = false;
  EstadoSound? _estado;
  List<PlaylistSound> _listas = const <PlaylistSound>[];

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    final SoundPlaylists s = ref.read(soundPlaylistsProvider);
    final bool activo = await s.activo();
    final (EstadoSound estado, List<PlaylistSound> listas) = await s.playlists();
    if (!mounted) return;
    setState(() {
      _activo = activo && estado != EstadoSound.ausente;
      _estado = estado;
      _listas = listas;
    });
  }

  Future<void> _cambiar(bool si) async {
    await ref.read(soundPlaylistsProvider).fijar(si);
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = context.l10n;
    final ScColors c = context.sc;
    final EstadoSound? e = _estado;
    final String? aviso = switch (e) {
      EstadoSound.ausente => l10n.hubSoundAusente,
      EstadoSound.apagado when _activo => l10n.hubSoundApagado,
      EstadoSound.sinPermiso when _activo => l10n.hubSoundSinPermiso,
      EstadoSound.listo when _activo && _listas.isEmpty => l10n.hubSoundVacio,
      _ => null,
    };
    return HealthCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(ScSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.hubSoundTitulo, style: context.text.titleMedium),
          const SizedBox(height: ScSpace.xs),
          Text(l10n.hubSoundTexto, style: context.text.bodySmall),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.hubSoundActivar),
            value: _activo,
            onChanged: e == null || e == EstadoSound.ausente ? null : _cambiar,
          ),
          if (aviso != null) Text(aviso, style: context.text.bodySmall?.copyWith(color: c.text2)),
          if (_activo && e == EstadoSound.listo)
            for (final PlaylistSound p in _listas)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.nombre),
                subtitle: Text(l10n.hubSoundCanciones(p.canciones)),
                trailing: IconButton(
                  tooltip: l10n.hubSoundReproducir,
                  icon: const Icon(Icons.play_arrow_rounded),
                  onPressed: () => ref.read(soundPlaylistsProvider).reproducir(p.id),
                ),
              ),
        ],
      ),
    );
  }
}
