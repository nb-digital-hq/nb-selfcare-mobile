import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Filas y columnas que desbordan ahora mismo, con la cadena de widgets que
/// las creó (lo que `takeException` no muestra).
String describeOverflows(WidgetTester tester) {
  final List<String> found = <String>[];
  void visit(RenderObject r) {
    if (r is RenderFlex && r.hasSize) {
      double total = 0;
      r.visitChildren((RenderObject ch) {
        if (ch is RenderBox && ch.hasSize) {
          total += r.direction == Axis.horizontal ? ch.size.width : ch.size.height;
        }
      });
      final double own = r.direction == Axis.horizontal ? r.size.width : r.size.height;
      if (total > own + 0.5) {
        final Object? creator = r.debugCreator;
        final String chain = creator is DebugCreator
            ? creator.element.debugGetCreatorChain(24)
            : '$creator';
        found.add('  +${(total - own).toStringAsFixed(1)} px $chain');
      }
    }
    r.visitChildren(visit);
  }

  for (final RenderView view in tester.binding.renderViews) {
    visit(view);
  }
  return found.isEmpty ? '' : '${found.join('\n')}\n';
}

/// Palabras que la pantalla parte por la mitad porque no caben en su columna, como
/// «Desa|yuno». Las que llevan guion o barra pueden cortarse por ahí.
Set<String> palabrasPartidas(WidgetTester tester) {
  final Set<String> partidas = <String>{};
  for (final RenderObject o in tester.allRenderObjects) {
    if (o is! RenderParagraph || !o.hasSize || o.debugNeedsLayout) continue;
    final String texto = o.text.toPlainText();
    for (final RegExpMatch m in RegExp(r'[\p{L}\p{N}]{2,}', unicode: true).allMatches(texto)) {
      final Set<int> renglones = <int>{
        for (final TextBox b in o.getBoxesForSelection(
          TextSelection(baseOffset: m.start, extentOffset: m.end),
        ))
          b.toRect().center.dy.round(),
      };
      if (renglones.length > 1) partidas.add('${m[0]} («$texto»)');
    }
  }
  return partidas;
}
