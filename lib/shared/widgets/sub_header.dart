import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/sc_colors.dart';
import '../theme/sc_theme.dart';
import '../theme/sc_tokens.dart';
import '../utils/responsive.dart';
import 'app_icons.dart';

/// Cabecera de las subvistas: atrás, título de una línea y acción opcional.
///
/// Es la misma anatomía en todas las apps móviles de la suite; las pestañas
/// raíz usan [TopBar] con el avatar a la izquierda.
class SubHeader extends StatelessWidget {
  const SubHeader({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
    this.fallbackRoute = '/hoy',
  });

  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  /// Destino cuando no hay pila a la que volver (p. ej. al abrir un enlace).
  final String fallbackRoute;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final double size = 20 * context.uiScale;
    return Padding(
      padding: const EdgeInsets.fromLTRB(ScSpace.s, ScSpace.s, ScSpace.m, ScSpace.s),
      child: Row(
        children: <Widget>[
          IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: onBack ?? () => _volver(context),
            icon: Icon(AppIcons.back, size: 24, color: c.text),
          ),
          const SizedBox(width: ScSpace.xs),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: ScFonts.display,
                fontSize: size,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.02 * size,
                color: c.text,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  void _volver(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(fallbackRoute);
    }
  }
}
