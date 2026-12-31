import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/clock/clock.dart';
import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/sc_colors.dart';
import '../../../shared/theme/sc_estilo.dart';
import '../../../shared/theme/sc_tokens.dart';
import '../../../shared/widgets/app_icons.dart';
import '../../../shared/widgets/chip_pill.dart';
import '../../../shared/widgets/health_card.dart';
import '../../../shared/widgets/section_head.dart';
import '../../../shared/widgets/sheet.dart';
import '../../../shared/widgets/sub_header.dart';
import '../../profile_goals/application/enlace_pc.dart';
import '../application/acompanante.dart';
import '../application/movimientos.dart';
import '../domain/rutina.dart';
import 'rutina_sesion_screen.dart';
import 'rutinas_l10n.dart';
import 'widgets/figura_movimiento.dart';

/// Las rutinas del ordenador y las que trae la app, listas para hacerlas paso a paso.
class RutinasScreen extends ConsumerWidget {
  const RutinasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScColors c = context.sc;
    final AppLocalizations l = context.l10n;
    final EstadoAcompanante e = ref.watch(acompananteProvider);
    final CatalogoMovimientos? catalogo = ref.watch(movimientosProvider).value;
    final bool vinculado = ref.watch(enlacePcProvider.select((EstadoEnlacePc s) => s.vinculado));
    const EdgeInsets cabecera = EdgeInsets.fromLTRB(4, ScSpace.l, 4, 10);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SubHeader(title: l.rutinasTitulo, fallbackRoute: '/cuerpo'),
            Expanded(
              child: catalogo == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        ScSpace.gutter,
                        0,
                        ScSpace.gutter,
                        ScSpace.xxl,
                      ),
                      children: <Widget>[
                        SectionHead(title: l.rutinasTuyas, padding: cabecera),
                        for (final Rutina r in e.rutinas)
                          if (r.bloques.isNotEmpty)
                            _TarjetaRutina(rutina: r, ejercicios: e.ejercicios, catalogo: catalogo),
                        if (e.rutinas.every((Rutina r) => r.bloques.isEmpty)) ...<Widget>[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              vinculado ? l.rutinasSinRutinas : l.rutinasSinPc,
                              style: context.type.caption.copyWith(color: c.text2),
                            ),
                          ),
                          if (!vinculado)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton(
                                onPressed: () => unawaited(context.push('/ajustes/hub')),
                                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                                child: Text(l.acompananteVincular),
                              ),
                            ),
                        ],
                        SectionHead(title: l.rutinasListas, padding: cabecera),
                        for (final Rutina r in catalogo.plantillas)
                          _TarjetaRutina(
                            rutina: r,
                            ejercicios: catalogo.ejercicios,
                            catalogo: catalogo,
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaRutina extends ConsumerWidget {
  const _TarjetaRutina({required this.rutina, required this.ejercicios, required this.catalogo});

  final Rutina rutina;
  final Map<String, EjercicioRutina> ejercicios;
  final CatalogoMovimientos catalogo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScColors c = context.sc;
    final AppLocalizations l = context.l10n;
    final int hoy = ref.watch(clockProvider).now().weekday;
    final int dia = rutina.diaQueToca(hoy) ?? 1;
    // La figura del primer ejercicio que la tenga: dice de qué va la rutina.
    final Movimiento? figura = <Movimiento?>[
      for (final BloqueRutina b in rutina.del(dia)) catalogo.de(b.ejercicio),
    ].nonNulls.firstOrNull;
    final String cuando = dia == hoy ? l.rutinaHoyToca : nombreDia(l, dia);

    return Padding(
      padding: const EdgeInsets.only(bottom: ScSpace.cardGap),
      child: HealthCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(ScSpace.l),
        onTap: () => unawaited(
          mostrarHojaMenu<void>(
            context,
            builder: (_) => _DetalleRutina(
              rutina: rutina,
              ejercicios: ejercicios,
              catalogo: catalogo,
              diaInicial: dia,
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 72,
              height: 72,
              padding: const EdgeInsets.all(ScSpace.xs),
              decoration: BoxDecoration(
                color: c.isFlat ? c.bg : c.soft,
                borderRadius: BorderRadius.circular(context.estilo.radioFila),
                border: c.isFlat ? Border.all(color: c.line2) : null,
              ),
              child: figura == null
                  ? Icon(AppIcons.pesa, color: c.isFlat ? c.text : c.accent)
                  : FiguraMovimiento(movimiento: figura, viva: false),
            ),
            const SizedBox(width: ScSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(nombreRutina(l, rutina), style: context.text.titleMedium),
                  if (notaRutina(l, rutina) case final String nota)
                    Text(nota, style: context.type.caption),
                  const SizedBox(height: 2),
                  Text(
                    '$cuando · ${l.rutinaMinutos(rutina.minutos(dia, ejercicios))}',
                    style: context.type.caption.copyWith(
                      color: c.isFlat ? c.text : c.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(AppIcons.chevronRight, color: c.text3),
          ],
        ),
      ),
    );
  }
}

/// Un día de la rutina con sus ejercicios, y el botón que la empieza.
class _DetalleRutina extends StatefulWidget {
  const _DetalleRutina({
    required this.rutina,
    required this.ejercicios,
    required this.catalogo,
    required this.diaInicial,
  });

  final Rutina rutina;
  final Map<String, EjercicioRutina> ejercicios;
  final CatalogoMovimientos catalogo;
  final int diaInicial;

  @override
  State<_DetalleRutina> createState() => _DetalleRutinaState();
}

class _DetalleRutinaState extends State<_DetalleRutina> {
  late int _dia = widget.diaInicial;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final AppLocalizations l = context.l10n;
    final List<BloqueRutina> bloques = widget.rutina.del(_dia);
    return Padding(
      padding: const EdgeInsets.fromLTRB(ScSpace.gutter, 0, ScSpace.gutter, ScSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(nombreRutina(l, widget.rutina), style: context.text.headlineSmall),
          Text(
            l.rutinaMinutos(widget.rutina.minutos(_dia, widget.ejercicios)),
            style: context.type.caption,
          ),
          const SizedBox(height: ScSpace.m),
          Wrap(
            spacing: ScSpace.s,
            runSpacing: ScSpace.s,
            children: <Widget>[
              for (final int d in widget.rutina.dias)
                ChipPill(
                  label: nombreDia(l, d, corto: true),
                  active: d == _dia,
                  onTap: () => setState(() => _dia = d),
                ),
            ],
          ),
          const SizedBox(height: ScSpace.s),
          for (final BloqueRutina b in bloques)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: ScSpace.xs),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 64,
                    height: 62,
                    child: switch (widget.catalogo.de(b.ejercicio)) {
                      final Movimiento m => FiguraMovimiento(movimiento: m),
                      null => Icon(AppIcons.pesa, color: c.text3),
                    },
                  ),
                  const SizedBox(width: ScSpace.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.ejercicios[b.ejercicio]?.nombre.segun(l.localeName) ?? b.ejercicio,
                          style: context.text.titleSmall,
                        ),
                        Text(
                          '${l.rutinaSeries(b.series)} · ${cantidadDeSerie(l, b.cantidad, porTiempo: widget.ejercicios[b.ejercicio]?.porTiempo ?? false)}',
                          style: context.type.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: ScSpace.m),
          FilledButton.icon(
            onPressed: () {
              final NavigatorState raiz = Navigator.of(context, rootNavigator: true)..pop();
              unawaited(
                raiz.push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => RutinaSesionScreen(
                      titulo: nombreRutina(l, widget.rutina),
                      pasos: pasosDeRutina(bloques, widget.ejercicios),
                      ejercicios: widget.ejercicios,
                      catalogo: widget.catalogo,
                    ),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(l.rutinaEmpezar),
          ),
        ],
      ),
    );
  }
}
