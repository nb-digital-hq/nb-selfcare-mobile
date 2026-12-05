import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/sc_colors.dart';
import '../../../shared/theme/sc_tokens.dart';
import '../../../shared/widgets/health_card.dart';
import '../../../shared/widgets/sub_header.dart';
import 'widgets/settings/pc_link_section.dart';

/// Categoría fija «NB Hub» de Configuración: continuidad con el ordenador.
///
/// Hoy el vínculo es el de NB SelfCare de escritorio (protocolo propio, red
/// local y TLS); cuando el vínculo unificado NB Mesh de NB Hub esté activo,
/// esta misma pantalla lo mostrará sin mover la categoría de sitio.
class HubScreen extends StatelessWidget {
  const HubScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                ],
              ),
            ),
            const SizedBox(height: ScSpace.sectionGap),
            const PcLinkSection(),
          ],
        ),
      ),
    );
  }
}
