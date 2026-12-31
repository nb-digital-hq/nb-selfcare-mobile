import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/clock/clock.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../shared/theme/sc_colors.dart';
import '../../../../shared/theme/sc_tokens.dart';
import '../../../../shared/widgets/app_icons.dart';
import '../../../../shared/widgets/health_card.dart';
import '../../application/acompanante.dart';
import '../../domain/compra.dart';
import '../../domain/rutina.dart';
import '../rutinas_l10n.dart';

class _Acceso extends StatelessWidget {
  const _Acceso({
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.ruta,
  });

  final IconData icono;
  final String titulo;
  final String detalle;
  final String ruta;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    return HealthCard(
      padding: const EdgeInsets.symmetric(horizontal: ScSpace.l, vertical: ScSpace.m),
      onTap: () => unawaited(context.push(ruta)),
      child: Row(
        children: <Widget>[
          Icon(icono, size: 22, color: c.isFlat ? c.text : c.accent),
          const SizedBox(width: ScSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(titulo, style: context.text.titleMedium),
                Text(detalle, style: context.type.caption),
              ],
            ),
          ),
          Icon(AppIcons.chevronRight, color: c.text3),
        ],
      ),
    );
  }
}

/// Entrada a la compra desde Comer, con lo que falta.
class AccesoCompra extends ConsumerWidget {
  const AccesoCompra({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l = context.l10n;
    final EstadoAcompanante e = ref.watch(acompananteProvider);
    final CompraSemana? s = e.compras.firstOrNull;
    final int faltan =
        (s == null ? 0 : s.productos.length - s.comprados) +
        e.propios.where((ProductoPropio p) => !p.comprado).length;
    final bool vacia = s == null && e.propios.isEmpty;
    return _Acceso(
      icono: Icons.shopping_basket_outlined,
      titulo: l.compraTitulo,
      detalle: vacia ? l.compraAccesoVacia : l.compraFaltan(faltan),
      ruta: '/compra',
    );
  }
}

/// Entrada a las rutinas desde Cuerpo, con la que toca hoy.
class AccesoRutinas extends ConsumerWidget {
  const AccesoRutinas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l = context.l10n;
    final EstadoAcompanante e = ref.watch(acompananteProvider);
    final int hoy = ref.watch(clockProvider).now().weekday;
    final Rutina? toca = e.rutinas.where((Rutina r) => r.dias.contains(hoy)).firstOrNull;
    return _Acceso(
      icono: Icons.self_improvement_rounded,
      titulo: l.rutinasTitulo,
      detalle: toca == null
          ? l.rutinasAccesoVacia
          : l.rutinaHoy(nombreRutina(l, toca), toca.minutos(hoy, e.ejercicios)),
      ruta: '/rutinas',
    );
  }
}
