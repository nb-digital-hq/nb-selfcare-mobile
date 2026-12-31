import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../shared/theme/sc_colors.dart';
import '../../../../shared/theme/sc_tokens.dart';
import '../../application/movimientos.dart';

/// La figura que enseña un ejercicio, en bucle. En papel y sin animaciones se queda en la
/// postura que lo define. Es decorativa: lo que hay que hacer lo dice el texto de al lado.
class FiguraMovimiento extends StatefulWidget {
  const FiguraMovimiento({super.key, required this.movimiento, this.viva = true});

  final Movimiento movimiento;
  final bool viva;

  @override
  State<FiguraMovimiento> createState() => _FiguraMovimientoState();
}

class _FiguraMovimientoState extends State<FiguraMovimiento> with SingleTickerProviderStateMixin {
  late final AnimationController _reloj = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(FiguraMovimiento viejo) {
    super.didUpdateWidget(viejo);
    _ajustar();
  }

  void _ajustar() {
    final bool moverse = widget.viva && !widget.movimiento.quieto && ScMotion.enabled(context);
    if (moverse && !_reloj.isAnimating) unawaited(_reloj.repeat());
    if (!moverse && _reloj.isAnimating) _reloj.stop();
    if (!moverse) _reloj.value = 0.5;
  }

  @override
  void dispose() {
    _reloj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 108 / 106,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _PintorDeFigura(
              reloj: _reloj,
              movimiento: widget.movimiento,
              tinta: c.text,
              acento: c.isFlat ? c.text : c.accent,
              mueble: c.isFlat ? c.text3 : c.line2,
              fondo: c.bg2,
              pesa: c.isFlat ? c.text : c.calories,
            ),
          ),
        ),
      ),
    );
  }
}

class _PintorDeFigura extends CustomPainter {
  _PintorDeFigura({
    required this.reloj,
    required this.movimiento,
    required this.tinta,
    required this.acento,
    required this.mueble,
    required this.fondo,
    required this.pesa,
  }) : super(repaint: reloj);

  final Animation<double> reloj;
  final Movimiento movimiento;
  final Color tinta;
  final Color acento;
  final Color mueble;
  final Color fondo;
  final Color pesa;

  @override
  void paint(Canvas canvas, Size size) {
    final double k = math.min(size.width / 108, size.height / 106);
    canvas
      ..save()
      ..translate((size.width - 108 * k) / 2, (size.height - 106 * k) / 2)
      ..scale(k)
      ..translate(4, 8);
    final List<double> a = movimiento.en((1 - math.cos(reloj.value * 2 * math.pi)) / 2);
    // El orden lo fija el exportador: cabeza, cuello, cadera, seis pares y los ojos.
    Offset p(int i) => Offset(a[i * 2], a[i * 2 + 1]);
    Paint trazo(Color color, double grosor) => Paint()
      ..color = color
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    void linea(List<Offset> puntos, Paint pintura) =>
        canvas.drawPath(Path()..addPolygon(puntos, false), pintura);

    linea(const <Offset>[Offset(4, 95), Offset(96, 95)], trazo(mueble, 1.2));
    final Paint m = trazo(mueble, 2.4);
    void patas(double x1, double x2, double y, double p1, double p2) {
      linea(<Offset>[Offset(x1, y), Offset(x2, y)], m);
      linea(<Offset>[Offset(p1, y), Offset(p1, 95)], m);
      linea(<Offset>[Offset(p2, y), Offset(p2, 95)], m);
    }

    switch (movimiento.objeto) {
      case 'silla':
        patas(16, 38, 65, 18, 36);
      case 'banco':
        patas(14, 62, 75.5, 20, 56);
      case 'barraFija':
        linea(const <Offset>[Offset(20, 6), Offset(80, 6)], m);
    }
    final Paint miembro = trazo(tinta, 4);
    for (final int i in const <int>[1, 0]) {
      linea(<Offset>[p(9 + i), p(11 + i), p(13 + i)], miembro);
    }
    linea(<Offset>[p(2), p(1)], trazo(acento, 6));
    linea(<Offset>[p(3), p(1), p(4)], miembro);
    final Paint relleno = Paint()..color = tinta;
    for (final int i in const <int>[1, 0]) {
      linea(<Offset>[p(3 + i), p(5 + i), p(7 + i)], miembro);
      canvas.drawCircle(p(7 + i), 2.3, relleno);
      if (movimiento.objeto == 'mancuernas' || movimiento.objeto == 'banco') {
        final Offset mano = p(7 + i);
        final Paint hierro = trazo(pesa, 2.4);
        for (final (Offset, Offset) s in const <(Offset, Offset)>[
          (Offset(-5, 0), Offset(5, 0)),
          (Offset(-5, -2.6), Offset(-5, 2.6)),
          (Offset(5, -2.6), Offset(5, 2.6)),
        ]) {
          canvas.drawLine(mano + s.$1, mano + s.$2, hierro);
        }
      }
    }
    canvas
      ..drawCircle(p(0), 6.5, Paint()..color = fondo)
      ..drawCircle(p(0), 6.5, trazo(tinta, 3));
    for (int i = 15; i * 2 + 1 < a.length; i++) {
      canvas.drawCircle(p(i), 0.95, relleno);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PintorDeFigura o) =>
      o.movimiento != movimiento || o.tinta != tinta || o.acento != acento || o.fondo != fondo;
}
