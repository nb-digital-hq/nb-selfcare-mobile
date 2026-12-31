import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sc_colors.dart';

/// Lenguajes de diseño de la suite: el segundo eje de la apariencia, aparte de
/// los cien temas.
///
/// Se guarda el mismo identificador que en el escritorio (`material`,
/// `cupertino`, `fluent`); en pantalla solo se ven Tonal, Suave y Nítido.
enum ScLenguaje {
  tonal('material'),
  suave('cupertino'),
  nitido('fluent');

  const ScLenguaje(this.id);

  final String id;

  /// Lenguaje guardado; cualquier valor desconocido vuelve al de fábrica.
  static ScLenguaje desde(String? id) =>
      ScLenguaje.values.firstWhere((ScLenguaje l) => l.id == id, orElse: () => ScLenguaje.tonal);
}

/// Cómo marca la barra inferior la pestaña activa.
enum ScIndicadorNav {
  /// Píldora tonal detrás del icono.
  pastilla,

  /// Píldora sólida de acento con el icono en tinta.
  solido,

  /// Barra corta de acento sobre el icono.
  barra,
}

/// Geometría, bordes e indicadores del lenguaje activo (`context.estilo`).
///
/// Los colores salen siempre del tema: el lenguaje solo decide la forma. El
/// Modo Papel pertenece al tema y manda sobre él: tinta plena, sin degradados.
@immutable
class ScEstilo extends ThemeExtension<ScEstilo> {
  const ScEstilo._({
    required this.lenguaje,
    required this.papel,
    required this.radioTarjeta,
    required this.radioFila,
    required this.radioControl,
    required this.radioChip,
    required this.radioHoja,
    required this.indicadorNav,
  });

  factory ScEstilo.de(ScLenguaje lenguaje, {required bool papel}) => switch (lenguaje) {
    ScLenguaje.tonal => ScEstilo._(
      lenguaje: lenguaje,
      papel: papel,
      radioTarjeta: papel ? 14 : 20,
      radioFila: papel ? 10 : 16,
      radioControl: papel ? 8 : 14,
      radioChip: pildora,
      radioHoja: papel ? 14 : 28,
      indicadorNav: ScIndicadorNav.pastilla,
    ),
    ScLenguaje.suave => ScEstilo._(
      lenguaje: lenguaje,
      papel: papel,
      radioTarjeta: papel ? 12 : 14,
      radioFila: papel ? 8 : 12,
      radioControl: papel ? 8 : 10,
      radioChip: pildora,
      radioHoja: 16,
      indicadorNav: ScIndicadorNav.solido,
    ),
    ScLenguaje.nitido => ScEstilo._(
      lenguaje: lenguaje,
      papel: papel,
      radioTarjeta: 6,
      radioFila: 4,
      radioControl: 4,
      radioChip: 4,
      radioHoja: 8,
      indicadorNav: ScIndicadorNav.barra,
    ),
  };

  /// Radio de una cápsula completa.
  static const double pildora = 999;

  final ScLenguaje lenguaje;
  final bool papel;

  /// Tarjetas y bloques grandes.
  final double radioTarjeta;

  /// Filas, casillas y piezas dentro de una tarjeta.
  final double radioFila;

  /// Botones, campos y controles.
  final double radioControl;

  /// Fichas de filtro e insignias ([pildora] = cápsula).
  final double radioChip;

  /// Esquinas de las hojas inferiores y los diálogos.
  final double radioHoja;

  final ScIndicadorNav indicadorNav;

  bool get _tonal => lenguaje == ScLenguaje.tonal;
  bool get _nitido => lenguaje == ScLenguaje.nitido;

  /// Ficha activa marcada con una barra inferior en lugar de relleno.
  bool get chipSubrayado => _nitido && !papel;

  /// Campos de texto con trazo inferior.
  bool get campoSubrayado => _nitido;

  /// La ventana entera lleva un tinte muy leve del acento.
  bool get fondoAmbiente => _nitido && !papel;

  /// Fondo de las pantallas principales: en Nítido deja ver el tinte continuo
  /// que pinta el armazón de la app.
  Color fondoRaiz(ScColors c) => fondoAmbiente ? Colors.transparent : c.bg;

  /// Radio de una pieza dibujada para Tonal con [base]: los otros lenguajes la
  /// cierran en su misma proporción.
  double radio(double base) => switch (lenguaje) {
    ScLenguaje.tonal => base,
    ScLenguaje.suave => base >= pildora ? base : math.min(base, math.max(6, base * 0.75)),
    ScLenguaje.nitido => math.min(base, base >= 18 ? radioTarjeta : radioControl),
  };

  /// Contorno de tarjetas y controles: tinta en papel, trazo fino en Suave y
  /// Nítido, ninguno en Tonal (ahí separa el tono).
  BorderSide borde(ScColors c) => papel
      ? BorderSide(color: c.line2, width: 1.5)
      : (_tonal ? BorderSide.none : BorderSide(color: c.line));

  /// Realce de un par de píxeles en el borde superior de las tarjetas: da
  /// volumen sin sombras.
  Gradient? bisel(ScColors c, Color fondo) => _tonal || papel
      ? null
      : LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0, -0.9),
          colors: <Color>[Color.alphaBlend(c.text.withValues(alpha: 0.05), fondo), fondo],
        );

  OutlinedBorder formaControl({BorderSide lado = BorderSide.none}) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioControl), side: lado);

  OutlinedBorder formaChip({BorderSide lado = BorderSide.none}) => radioChip >= pildora
      ? StadiumBorder(side: lado)
      : RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioChip), side: lado);

  @override
  ScEstilo copyWith() => this;

  // El cambio de lenguaje es inmediato: no se interpolan formas a medias.
  @override
  ScEstilo lerp(covariant ThemeExtension<ScEstilo>? other, double t) =>
      other is ScEstilo && t >= 0.5 ? other : this;
}

/// Acceso ergonómico: `context.estilo.radioTarjeta`.
extension ScEstiloContext on BuildContext {
  ScEstilo get estilo =>
      Theme.of(this).extension<ScEstilo>() ?? ScEstilo.de(ScLenguaje.tonal, papel: sc.isFlat);
}
