import 'package:material_ui/material_ui.dart';

import '../theme/sc_colors.dart';
import '../theme/sc_estilo.dart';
import '../theme/sc_theme.dart';
import '../theme/sc_tokens.dart';

/// Píldora de selección o filtro.
///
/// En color, la activa se rellena con el tono suave de su color y la inactiva
/// es una superficie neutra; en papel, la activa se invierte (tinta de fondo).
class ChipPill extends StatelessWidget {
  const ChipPill({
    super.key,
    required this.label,
    this.active = false,
    this.icon,
    this.iconColor,
    this.onTap,
    this.activeColor,
  });

  final String label;
  final bool active;
  final IconData? icon;
  final Color? iconColor;
  final VoidCallback? onTap;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final ScEstilo e = context.estilo;
    final Color tint = activeColor ?? c.accent;
    final Color background = c.isFlat
        ? (active ? c.text : c.bg2)
        : (active ? tint.withValues(alpha: e.chipSubrayado ? 0.10 : 0.18) : c.bg3);
    final Color foreground = c.isFlat ? (active ? c.bg : c.text) : (active ? tint : c.text);
    final Color resolvedIconColor = c.isFlat
        ? foreground
        : (iconColor ?? (active ? tint : c.text2));

    return Semantics(
      selected: active,
      button: onTap != null,
      child: AnimatedContainer(
        duration: ScMotion.of(context, ScMotion.quick),
        curve: ScMotion.ease,
        decoration: ShapeDecoration(
          color: background,
          shape: e.formaChip(lado: e.borde(c)),
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: e.formaChip(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              // La activa de Nítido lleva la barra de acento por dentro del borde.
              foregroundDecoration: e.chipSubrayado && active
                  ? BoxDecoration(
                      border: Border(bottom: BorderSide(color: tint, width: 2)),
                    )
                  : null,
              // Zona táctil mínima de 48 dp (pautas de accesibilidad de Android).
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.fromLTRB(icon != null ? 12 : 16, 8, 16, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (icon != null) ...<Widget>[
                      Icon(icon, size: 16, color: resolvedIconColor),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontFamily: ScFonts.ui,
                          fontSize: 13,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                          color: foreground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
