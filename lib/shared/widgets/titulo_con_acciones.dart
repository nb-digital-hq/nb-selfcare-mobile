import 'package:material_ui/material_ui.dart';

/// Título con sus acciones a la derecha.
///
/// Con la letra del sistema ampliada (o en una pantalla muy estrecha) las acciones
/// bajan a su propia línea: el título no se parte letra a letra ni la fila desborda.
/// Mide su hueco, así que no sirve dentro de un `IntrinsicHeight`.
class TituloConAcciones extends StatelessWidget {
  const TituloConAcciones({
    super.key,
    required this.titulo,
    required this.acciones,
    this.anchoMinimo = 225,
  });

  final Widget titulo;
  final List<Widget> acciones;

  /// Ancho, medido con la letra a tamaño normal, desde el que todo cabe en una línea.
  final double anchoMinimo;

  @override
  Widget build(BuildContext context) {
    final double escala = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints limites) {
        if (limites.maxWidth / escala >= anchoMinimo) {
          return Row(
            children: <Widget>[
              Expanded(child: titulo),
              ...acciones,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            titulo,
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: acciones,
            ),
          ],
        );
      },
    );
  }
}
