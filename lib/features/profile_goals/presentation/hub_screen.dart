import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/sc_colors.dart';
import '../../../shared/theme/sc_tokens.dart';
import '../../../shared/widgets/health_card.dart';
import '../../../shared/widgets/sub_header.dart';
import '../application/enlace_pc.dart';
import 'widgets/settings/books_lectura_card.dart';
import 'widgets/settings/pc_link_section.dart';
import 'widgets/settings/sound_playlists_card.dart';

/// Categoría fija «NB Hub» de Configuración: continuidad con el ordenador.
///
/// El vínculo es el de NB SelfCare de escritorio (protocolo propio, red local y
/// TLS). El vínculo único NB Mesh de la suite lo gestiona NB Hub Mobile; la
/// segunda tarjeta explica qué llega al ecosistema de NB Hub (tablero, NB
/// Spotlight, Agenda de Vida) y que los enlaces `nb-selfcare://` abren esta app.
class HubScreen extends ConsumerWidget {
  const HubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final EstadoEnlacePc enlace = ref.watch(enlacePcProvider);
    final ScColors c = context.sc;
    final AppLocalizations l10n = context.l10n;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(ScSpace.gutter, 0, ScSpace.gutter, ScSpace.xxl),
          children: <Widget>[
            const SubHeader(title: 'NB Hub'),
            HealthCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(ScSpace.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(l10n.hubEstadoTitulo, style: context.text.titleMedium),
                  const SizedBox(height: ScSpace.xs),
                  Text(l10n.hubEstadoTexto, style: context.text.bodySmall),
                  if (!enlace.cargando) ...<Widget>[
                    const SizedBox(height: ScSpace.s),
                    Text(
                      enlace.vinculado ? l10n.hubEstadoVinculado : l10n.hubEstadoSinVincular,
                      style: context.text.labelLarge?.copyWith(
                        color: enlace.vinculado ? c.accent : c.text2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: ScSpace.sectionGap),
            const PcLinkSection(),
            const SizedBox(height: ScSpace.sectionGap),
            HealthCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(ScSpace.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(l10n.hubSuiteTitulo, style: context.text.titleMedium),
                  const SizedBox(height: ScSpace.xs),
                  Text(l10n.hubSuiteTablero, style: context.text.bodySmall),
                  const SizedBox(height: ScSpace.s),
                  Text(l10n.hubSuiteAgenda, style: context.text.bodySmall),
                  const SizedBox(height: ScSpace.s),
                  Text(l10n.hubSuiteEnlaces, style: context.text.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: ScSpace.sectionGap),
            const SoundPlaylistsCard(),
            const SizedBox(height: ScSpace.sectionGap),
            const BooksLecturaCard(),
          ],
        ),
      ),
    );
  }
}
