import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/domain/enums.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/platform/device_gateway.dart';
import '../../../shared/theme/sc_colors.dart';
import '../../../shared/theme/sc_tokens.dart';
import '../../../shared/widgets/app_icons.dart';
import '../../../shared/widgets/chip_pill.dart';
import '../../../shared/widgets/progress_bar.dart';
import '../../body_metrics/application/workout_service.dart';
import '../../body_metrics/presentation/widgets/cuerpo/movement_section.dart';
import '../application/movimientos.dart';
import '../domain/rutina.dart';
import 'widgets/figura_movimiento.dart';

/// Un día de una rutina de principio a fin. Las series por repeticiones esperan a que la
/// persona diga «Hecha»; las que se sostienen y los descansos cuentan solos. Al terminar
/// se puede guardar como entrenamiento con el tiempo real.
class RutinaSesionScreen extends ConsumerStatefulWidget {
  const RutinaSesionScreen({
    super.key,
    required this.titulo,
    required this.pasos,
    required this.ejercicios,
    required this.catalogo,
  });

  final String titulo;
  final List<PasoRutina> pasos;
  final Map<String, EjercicioRutina> ejercicios;
  final CatalogoMovimientos catalogo;

  @override
  ConsumerState<RutinaSesionScreen> createState() => _RutinaSesionScreenState();
}

class _RutinaSesionScreenState extends ConsumerState<RutinaSesionScreen> {
  final Stopwatch _paso = Stopwatch();
  late final DeviceGateway _telefono = ref.read(deviceGatewayProvider);
  Timer? _tic;
  int _indice = 0;
  Duration _activo = Duration.zero;
  bool _hecha = false;
  bool _guardando = false;
  RpeIntensity _intensidad = RpeIntensity.moderate;

  @override
  void initState() {
    super.initState();
    _paso.start();
    _tic = Timer.periodic(const Duration(milliseconds: 250), (_) => _latir());
    unawaited(_telefono.mantenerPantalla(encendida: true));
  }

  @override
  void dispose() {
    _tic?.cancel();
    unawaited(_telefono.mantenerPantalla(encendida: false));
    super.dispose();
  }

  /// Lo que dura el paso, o `null` si espera a la persona.
  int? get _limite => switch (widget.pasos[_indice]) {
    PasoDescanso(:final int segundos) => segundos,
    PasoSerie(:final int cantidad, :final bool porTiempo) => porTiempo ? cantidad : null,
  };

  void _latir() {
    if (_hecha || !_paso.isRunning) return;
    final int? limite = _limite;
    if (limite != null && _paso.elapsed.inSeconds >= limite) {
      unawaited(_telefono.vibrate(const <int>[0, 180, 90, 180]));
      _avanzar(1);
    } else {
      setState(() {});
    }
  }

  void _avanzar(int s) {
    if (_hecha) return;
    setState(() {
      _activo += _paso.elapsed;
      _paso
        ..reset()
        ..start();
      if (_indice + s >= widget.pasos.length) {
        _paso.stop();
        _hecha = true;
      } else {
        _indice = math.max(0, _indice + s);
      }
    });
    if (_hecha) unawaited(HapticFeedback.mediumImpact());
  }

  void _alternar() => setState(() => _paso.isRunning ? _paso.stop() : _paso.start());

  int get _minutos => math.max(1, (_activo.inSeconds / 60).round());

  Future<void> _guardar() async {
    if (_guardando) return;
    setState(() => _guardando = true);
    await ref
        .read(workoutServiceProvider)
        .log(
          category: WorkoutCategory.calisthenics,
          intensity: _intensidad,
          durationMinutes: _minutos,
        );
    if (mounted) Navigator.of(context).pop();
  }

  static String _reloj(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  String _nombre(AppLocalizations l, String id) =>
      widget.ejercicios[id]?.nombre.segun(l.localeName) ?? id;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final AppLocalizations l = context.l10n;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ScSpace.gutter, ScSpace.s, ScSpace.gutter, ScSpace.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  IconButton(
                    tooltip: l.commonClose,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: c.text),
                  ),
                  Expanded(
                    child: Text(
                      widget.titulo,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: ScSpace.s),
              ScProgressBar(value: _hecha ? 1 : _indice / widget.pasos.length, height: 6),
              const SizedBox(height: ScSpace.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l.careSessionStepOf(
                        '${math.min(_indice + 1, widget.pasos.length)}',
                        '${widget.pasos.length}',
                      ),
                      style: context.type.caption,
                    ),
                  ),
                  Text(_reloj(_activo + _paso.elapsed), style: context.type.caption),
                ],
              ),
              Expanded(child: _hecha ? _final(context, l) : _enCurso(context, l)),
              if (!_hecha) _botones(l),
            ],
          ),
        ),
      ),
    );
  }

  Widget _enCurso(BuildContext context, AppLocalizations l) {
    final ScColors c = context.sc;
    final PasoRutina paso = widget.pasos[_indice];
    final PasoSerie? siguiente = widget.pasos.skip(_indice + 1).whereType<PasoSerie>().firstOrNull;
    // En el descanso se enseña lo que viene, para prepararse.
    final String? ejercicio = paso is PasoSerie ? paso.ejercicio : siguiente?.ejercicio;
    final Movimiento? figura = ejercicio == null ? null : widget.catalogo.de(ejercicio);
    final int? limite = _limite;
    final String cuenta = limite != null
        ? '${math.max(0, limite - _paso.elapsed.inSeconds)}'
        : l.rutinaRepeticiones((paso as PasoSerie).cantidad);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints caja) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: caja.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              SizedBox(
                height: (caja.maxHeight * 0.52).clamp(120.0, 420.0),
                child: Opacity(
                  opacity: paso is PasoDescanso && !c.isFlat ? 0.45 : 1,
                  child: figura == null
                      ? Icon(AppIcons.pesa, size: 96, color: c.text3)
                      : FiguraMovimiento(
                          key: ValueKey<String>(ejercicio!),
                          movimiento: figura,
                          viva: _paso.isRunning && paso is PasoSerie,
                        ),
                ),
              ),
              const SizedBox(height: ScSpace.m),
              Semantics(
                liveRegion: true,
                child: Text(
                  paso is PasoSerie ? _nombre(l, paso.ejercicio) : l.rutinaDescansa,
                  textAlign: TextAlign.center,
                  style: context.text.headlineSmall,
                ),
              ),
              const SizedBox(height: ScSpace.xs),
              Text(
                cuenta,
                textAlign: TextAlign.center,
                style: (limite == null ? context.type.metricM : context.type.metricXL).copyWith(
                  color: c.isFlat ? c.text : c.accent,
                ),
              ),
              const SizedBox(height: ScSpace.xs),
              Text(
                switch (paso) {
                  PasoSerie(:final int serie, :final int series) => l.rutinaSerie(serie, series),
                  PasoDescanso() =>
                    siguiente == null
                        ? ''
                        : l.rutinaViene(
                            _nombre(l, siguiente.ejercicio),
                            siguiente.serie,
                            siguiente.series,
                          ),
                },
                textAlign: TextAlign.center,
                style: context.type.caption,
              ),
              const SizedBox(height: ScSpace.s),
              Text(
                l.rutinaSeguridad,
                textAlign: TextAlign.center,
                style: context.type.caption.copyWith(color: c.text3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _botones(AppLocalizations l) {
    final bool cuentaSola = _limite != null;
    final bool descanso = widget.pasos[_indice] is PasoDescanso;
    return Row(
      children: <Widget>[
        IconButton.outlined(
          tooltip: l.rutinaAnterior,
          onPressed: _indice == 0 ? null : () => _avanzar(-1),
          icon: const Icon(Icons.skip_previous_rounded),
        ),
        const SizedBox(width: ScSpace.s),
        Expanded(
          child: cuentaSola
              ? FilledButton.icon(
                  onPressed: _alternar,
                  icon: Icon(_paso.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  label: Text(_paso.isRunning ? l.careSessionPause : l.careSessionResume),
                )
              : FilledButton.icon(
                  onPressed: () {
                    unawaited(HapticFeedback.selectionClick());
                    _avanzar(1);
                  },
                  icon: const Icon(AppIcons.check),
                  label: Text(l.rutinaHecha),
                ),
        ),
        const SizedBox(width: ScSpace.s),
        IconButton.outlined(
          tooltip: descanso ? l.rutinaSaltarDescanso : l.rutinaSaltar,
          onPressed: () => _avanzar(1),
          icon: const Icon(Icons.skip_next_rounded),
        ),
      ],
    );
  }

  Widget _final(BuildContext context, AppLocalizations l) {
    final ScColors c = context.sc;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.check_circle_rounded, size: 72, color: c.isFlat ? c.text : c.success),
            const SizedBox(height: ScSpace.m),
            Text(l.careSessionDone, textAlign: TextAlign.center, style: context.text.headlineSmall),
            Text(
              '${widget.titulo} · ${l.rutinaMinutosReales(_minutos)}',
              textAlign: TextAlign.center,
              style: context.type.caption,
            ),
            const SizedBox(height: ScSpace.xl),
            Text(l.rutinaComoFue, textAlign: TextAlign.center, style: context.type.body),
            const SizedBox(height: ScSpace.m),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: ScSpace.s,
              runSpacing: ScSpace.s,
              children: <Widget>[
                for (final RpeIntensity i in RpeIntensity.values)
                  ChipPill(
                    label: i.label(l),
                    active: i == _intensidad,
                    onTap: () => setState(() => _intensidad = i),
                  ),
              ],
            ),
            const SizedBox(height: ScSpace.xl),
            FilledButton(
              onPressed: _guardando ? null : () => unawaited(_guardar()),
              child: Text(l.rutinaGuardar),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.rutinaSinGuardar),
            ),
          ],
        ),
      ),
    );
  }
}
