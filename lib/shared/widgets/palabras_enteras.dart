import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Encoge un texto lo justo para que su palabra más larga quepa entera en la columna.
///
/// Un texto normal corta la palabra que no cabe («Carbohidra|tos»), y eso pasa en las
/// columnas estrechas con la letra del teléfono ampliada. Si todo cabe no cambia nada.
/// Responde a las medidas intrínsecas, así que sirve también dentro de un `IntrinsicHeight`.
class PalabrasEnteras extends SingleChildRenderObjectWidget {
  const PalabrasEnteras({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPalabrasEnteras();
}

class _RenderPalabrasEnteras extends RenderProxyBox {
  double _escala = 1;

  double _escalaPara(double ancho) {
    final double palabra = child?.getMinIntrinsicWidth(double.infinity) ?? 0;
    return ancho.isFinite && ancho > 0 && palabra > ancho ? ancho / palabra : 1;
  }

  /// El hueco visto por el texto antes de encogerse.
  BoxConstraints _hueco(BoxConstraints k, double e) => e == 1
      ? k
      : BoxConstraints(
          minWidth: k.minWidth / e,
          // Un pelo de más: el redondeo no debe volver a partir la palabra.
          maxWidth: k.maxWidth / e + 0.01,
          minHeight: k.minHeight / e,
          maxHeight: k.maxHeight / e,
        );

  @override
  void performLayout() {
    _escala = _escalaPara(constraints.maxWidth);
    child!.layout(_hueco(constraints, _escala), parentUsesSize: true);
    size = constraints.constrain(child!.size * _escala);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final double e = _escalaPara(constraints.maxWidth);
    return constraints.constrain(child!.getDryLayout(_hueco(constraints, e)) * e);
  }

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    final double e = _escalaPara(constraints.maxWidth);
    final double? b = child!.getDryBaseline(_hueco(constraints, e), baseline);
    return b == null ? null : b * e;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final double? b = child!.getDistanceToActualBaseline(baseline);
    return b == null ? null : b * _escala;
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    final double e = _escalaPara(width);
    return child!.getMinIntrinsicHeight(width / e) * e;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    final double e = _escalaPara(width);
    return child!.getMaxIntrinsicHeight(width / e) * e;
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.scaleByDouble(_escala, _escala, 1, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => _escala == 1
      ? super.hitTestChildren(result, position: position)
      : result.addWithPaintTransform(
          transform: Matrix4.diagonal3Values(_escala, _escala, 1),
          position: position,
          hitTest: (BoxHitTestResult r, Offset p) => super.hitTestChildren(r, position: p),
        );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_escala == 1) return super.paint(context, offset);
    layer = context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.diagonal3Values(_escala, _escala, 1),
      super.paint,
      oldLayer: layer is TransformLayer ? layer! as TransformLayer : null,
    );
  }
}
