import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/sc_colors.dart';
import '../../../shared/theme/sc_tokens.dart';
import '../../../shared/widgets/app_icons.dart';
import '../../../shared/widgets/chip_pill.dart';
import '../../../shared/widgets/health_card.dart';
import '../../../shared/widgets/progress_bar.dart';
import '../../../shared/widgets/sub_header.dart';
import '../../../shared/widgets/undo_snackbar.dart';
import '../../profile_goals/application/enlace_pc.dart';
import '../application/acompanante.dart';
import '../domain/compra.dart';

String nombreCategoria(AppLocalizations l, CategoriaCompra c) => switch (c) {
  CategoriaCompra.proteinas => l.compraProteinas,
  CategoriaCompra.lacteos => l.compraLacteos,
  CategoriaCompra.frutasYVerduras => l.compraFrutas,
  CategoriaCompra.cereales => l.compraCereales,
  CategoriaCompra.legumbres => l.compraLegumbres,
  CategoriaCompra.despensa => l.compraDespensa,
};

/// «× 5», «750 ml» o «1,2 kg».
String cantidadDe(AppLocalizations l, ProductoCompra p) {
  final int? n = p.unidades;
  if (n != null) return '× $n';
  final bool grande = p.gramos >= 1000;
  final String cifra = NumberFormat(
    grande ? '0.##' : '0',
    l.localeName,
  ).format(grande ? p.gramos / 1000 : p.gramos);
  return '$cifra ${p.liquido ? (grande ? 'l' : 'ml') : (grande ? 'kg' : 'g')}';
}

/// La lista de la compra: lo que el ordenador calculó del plan de la semana y lo que se
/// añade aquí. Se marca sin conexión; las casillas vuelven al ordenador al sincronizar.
class CompraScreen extends ConsumerStatefulWidget {
  const CompraScreen({super.key});

  @override
  ConsumerState<CompraScreen> createState() => _CompraScreenState();
}

class _CompraScreenState extends ConsumerState<CompraScreen> {
  final TextEditingController _texto = TextEditingController();
  final FocusNode _foco = FocusNode();
  int _semana = 0;

  @override
  void initState() {
    super.initState();
    unawaited(
      Future<void>.microtask(
        () => ref.read(enlacePcProvider.notifier).sincronizar(silencioso: true),
      ),
    );
  }

  @override
  void dispose() {
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _anadir() async {
    if (await ref.read(acompananteProvider.notifier).anadir(_texto.text)) _texto.clear();
    // Se suele añadir varias cosas seguidas.
    if (mounted) _foco.requestFocus();
  }

  Future<void> _quitar(Future<void> Function(Acompanante a) accion) async {
    final Acompanante a = ref.read(acompananteProvider.notifier);
    final List<ProductoPropio> antes = ref.read(acompananteProvider).propios;
    await accion(a);
    if (!mounted) return;
    showUndoSnackBar(
      context,
      message: context.l10n.compraQuitado,
      onUndo: () => unawaited(a.restaurarPropios(antes)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final AppLocalizations l = context.l10n;
    final EstadoAcompanante e = ref.watch(acompananteProvider);
    final bool vinculado = ref.watch(enlacePcProvider.select((EstadoEnlacePc s) => s.vinculado));
    final Acompanante acciones = ref.read(acompananteProvider.notifier);
    final CompraSemana? lista = e.compras.isEmpty
        ? null
        : e.compras[_semana.clamp(0, e.compras.length - 1)];
    final int total = (lista?.productos.length ?? 0) + e.propios.length;
    final int hechos =
        (lista?.comprados ?? 0) + e.propios.where((ProductoPropio p) => p.comprado).length;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SubHeader(title: l.compraTitulo, fallbackRoute: '/comer'),
            if (total > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(ScSpace.gutter, 0, ScSpace.gutter, ScSpace.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      hechos == total ? l.compraTodo : l.compraAvance(hechos, total),
                      style: context.type.label,
                    ),
                    const SizedBox(height: ScSpace.s),
                    ScProgressBar(value: hechos / total, semanticsLabel: l.compraTitulo),
                  ],
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(ScSpace.gutter, 0, ScSpace.gutter, ScSpace.xxl),
                children: <Widget>[
                  if (e.compras.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: ScSpace.m),
                      child: Wrap(
                        spacing: ScSpace.s,
                        runSpacing: ScSpace.s,
                        children: <Widget>[
                          for (final (int i, CompraSemana s) in e.compras.indexed)
                            ChipPill(
                              label: l.compraSemanaDel(
                                DateFormat.MMMd(l.localeName).format(DateTime.parse(s.semana)),
                              ),
                              active: identical(s, lista),
                              onTap: () => setState(() => _semana = i),
                            ),
                        ],
                      ),
                    ),
                  if (lista != null)
                    for (final CategoriaCompra cat in CategoriaCompra.values)
                      if (lista.productos.any((ProductoCompra p) => p.categoria == cat))
                        _Grupo(
                          titulo: nombreCategoria(l, cat),
                          filas: <Widget>[
                            for (final ProductoCompra p in lista.productos)
                              if (p.categoria == cat)
                                _Fila(
                                  key: ValueKey<String>('${lista.semana}|${p.clave}'),
                                  texto: p.nombre.segun(l.localeName),
                                  cantidad: cantidadDe(l, p),
                                  hecho: p.comprado,
                                  alCambiar: (bool v) => unawaited(
                                    acciones.marcar(lista.semana, p.clave, comprado: v),
                                  ),
                                ),
                          ],
                        ),
                  _Grupo(
                    titulo: l.compraAnadido,
                    accion: e.propios.any((ProductoPropio p) => p.comprado)
                        ? TextButton(
                            onPressed: () =>
                                unawaited(_quitar((Acompanante a) => a.quitarPropiosComprados())),
                            child: Text(l.compraQuitarComprado),
                          )
                        : null,
                    filas: <Widget>[
                      for (final ProductoPropio p in e.propios)
                        _Fila(
                          key: ValueKey<String>('propio|${p.texto}'),
                          texto: p.texto,
                          hecho: p.comprado,
                          alCambiar: (bool v) =>
                              unawaited(acciones.marcarPropio(p.texto, comprado: v)),
                          alQuitar: () =>
                              unawaited(_quitar((Acompanante a) => a.quitarPropio(p.texto))),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: ScSpace.s),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: TextField(
                                controller: _texto,
                                focusNode: _foco,
                                textInputAction: TextInputAction.done,
                                textCapitalization: TextCapitalization.sentences,
                                inputFormatters: <TextInputFormatter>[
                                  LengthLimitingTextInputFormatter(80),
                                ],
                                decoration: InputDecoration(hintText: l.compraAnadirPista),
                                onSubmitted: (_) => unawaited(_anadir()),
                              ),
                            ),
                            const SizedBox(width: ScSpace.s),
                            IconButton.filled(
                              tooltip: l.compraAnadir,
                              onPressed: () => unawaited(_anadir()),
                              icon: const Icon(AppIcons.add),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (lista == null) _SinPlan(vinculado: vinculado),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo({required this.titulo, required this.filas, this.accion});

  final String titulo;
  final List<Widget> filas;
  final Widget? accion;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ScSpace.cardGap),
    child: HealthCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.fromLTRB(ScSpace.l, ScSpace.m, ScSpace.s, ScSpace.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Semantics(header: true, child: Text(titulo, style: context.type.label)),
              ),
              ?accion,
            ],
          ),
          ...filas,
        ],
      ),
    ),
  );
}

class _Fila extends StatelessWidget {
  const _Fila({
    super.key,
    required this.texto,
    required this.hecho,
    required this.alCambiar,
    this.cantidad,
    this.alQuitar,
  });

  final String texto;
  final String? cantidad;
  final bool hecho;
  final ValueChanged<bool> alCambiar;
  final VoidCallback? alQuitar;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final TextStyle? estilo = context.text.titleSmall;
    return Row(
      children: <Widget>[
        Expanded(
          child: MergeSemantics(
            child: InkWell(
              onTap: () {
                unawaited(HapticFeedback.selectionClick());
                alCambiar(!hecho);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: <Widget>[
                    Checkbox(value: hecho, onChanged: (bool? v) => alCambiar(v ?? false)),
                    const SizedBox(width: ScSpace.xs),
                    Expanded(
                      child: Text(
                        texto,
                        style: estilo?.copyWith(
                          color: hecho ? c.text3 : c.text,
                          decoration: hecho ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    if (cantidad != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: ScSpace.s),
                        child: Text(cantidad!, style: context.type.caption),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (alQuitar != null)
          IconButton(
            tooltip: context.l10n.compraQuitar(texto),
            onPressed: alQuitar,
            icon: Icon(AppIcons.close, size: 18, color: c.text3),
          ),
      ],
    );
  }
}

/// Cómo llega la lista del plan, según haya un ordenador vinculado o no.
class _SinPlan extends StatelessWidget {
  const _SinPlan({required this.vinculado});

  final bool vinculado;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final AppLocalizations l = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ScSpace.xs, vertical: ScSpace.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            vinculado ? l.compraSinPlan : l.compraSinPc,
            style: context.type.caption.copyWith(color: c.text2),
          ),
          if (!vinculado)
            TextButton(
              onPressed: () => unawaited(context.push('/ajustes/hub')),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(l.acompananteVincular),
            ),
        ],
      ),
    );
  }
}
