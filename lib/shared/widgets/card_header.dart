import 'package:material_ui/material_ui.dart';

import '../theme/sc_colors.dart';
import '../theme/sc_tokens.dart';
import 'palabras_enteras.dart';

/// Encabezado de tarjeta: icono del color de su categoría, título y subtítulo
/// opcional debajo, con una acción a la derecha.
///
/// El icono va sin caja y en el tono del texto secundario: el color de
/// categoría se reserva para los datos (anillos, barras), de modo que cada
/// pantalla tenga un solo acento y los colores signifiquen siempre lo mismo.
class CardHeader extends StatelessWidget {
  const CardHeader({
    super.key,
    required this.title,
    required this.icon,
    this.subtitle,
    this.tone,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color? tone;
  final Widget? trailing;

  static const double _trailingMaxWidth = 168;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final Color tint = c.isFlat ? c.text : c.text2;
    // Con la letra ampliada en una pantalla estrecha, la acción baja a su propia línea:
    // a su lado, al título no le quedaba ni una palabra de ancho.
    final double escala = MediaQuery.textScalerOf(context).scale(14) / 14;
    final bool apilada =
        trailing != null &&
        trailing is! IconButton &&
        MediaQuery.sizeOf(context).width / escala < 300;
    final Widget fila = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 20, color: tint),
        ),
        const SizedBox(width: ScSpace.s + 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              PalabrasEnteras(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleLarge,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: ScSpace.xxs),
                Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.caption,
                ),
              ],
            ],
          ),
        ),
        // La acción ocupa solo lo que necesita, con un tope: una insignia
        // larga (o el texto grande del sistema) se recorta en vez de
        // desbordar, y el título conserva el resto del ancho. (Un Flexible le
        // reservaba la mitad de la fila aunque fuera pequeña.)
        if (trailing != null && !apilada) ...<Widget>[
          const SizedBox(width: ScSpace.s),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _trailingMaxWidth),
            child: trailing!,
          ),
        ],
      ],
    );
    if (!apilada) return fila;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        fila,
        const SizedBox(height: ScSpace.xs),
        Align(alignment: AlignmentDirectional.centerEnd, child: trailing),
      ],
    );
  }
}

/// Rótulo compacto de tarjeta de métrica: icono pequeño de color + nombre.
class MetricLabel extends StatelessWidget {
  const MetricLabel({super.key, required this.icon, required this.label, this.tone, this.trailing});

  final IconData icon;
  final String label;
  final Color? tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    return Row(
      children: <Widget>[
        Icon(icon, size: 17, color: c.isFlat ? c.text : c.text2),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.label,
          ),
        ),
        if (trailing != null) Flexible(child: trailing!),
      ],
    );
  }
}
