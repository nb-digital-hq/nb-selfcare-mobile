/// La lista de la compra que el ordenador calcula a partir del plan de la semana, y lo
/// que la persona añade a mano en el teléfono.
library;

/// Un nombre en los tres idiomas de la app.
class NombreTrilingue {
  const NombreTrilingue(this.es, this.en, this.pt);

  factory NombreTrilingue.desdeJson(Object? json) {
    if (json is! Map<String, Object?>) throw const FormatException('nombre');
    return NombreTrilingue(
      textoAcotado(json['es']),
      textoAcotado(json['en']),
      textoAcotado(json['pt']),
    );
  }

  final String es;
  final String en;
  final String pt;

  String segun(String idioma) => switch (idioma) {
    'en' => en,
    'pt' => pt,
    _ => es,
  };
}

String textoAcotado(Object? v) =>
    v is String && v.isNotEmpty && v.length <= 200 ? v : throw const FormatException('texto');

int enteroEntre(Object? v, int minimo, int maximo) =>
    v is int && v >= minimo && v <= maximo ? v : throw const FormatException('entero');

List<T> listaDe<T>(Object? v, int maximo, T Function(Map<String, Object?> json) leer) {
  if (v is! List || v.length > maximo) throw const FormatException('lista');
  return <T>[
    for (final Object? x in v)
      if (x is Map<String, Object?>) leer(x) else throw const FormatException('elemento'),
  ];
}

/// Pasillo de la tienda, en el orden en que se muestran.
enum CategoriaCompra {
  proteinas,
  lacteos,
  frutasYVerduras,
  cereales,
  legumbres,
  despensa;

  static CategoriaCompra desde(Object? v) =>
      values.firstWhere((CategoriaCompra c) => c.name == v, orElse: () => CategoriaCompra.despensa);
}

class ProductoCompra {
  const ProductoCompra({
    required this.clave,
    required this.nombre,
    required this.categoria,
    required this.gramos,
    required this.unidades,
    required this.liquido,
    required this.comprado,
  });

  factory ProductoCompra.desdeJson(Map<String, Object?> j) {
    final Object? gramos = j['gramos'];
    if (gramos is! num || !gramos.isFinite || gramos < 0) throw const FormatException('gramos');
    return ProductoCompra(
      clave: textoAcotado(j['clave']),
      nombre: NombreTrilingue.desdeJson(j['nombre']),
      categoria: CategoriaCompra.desde(j['categoria']),
      gramos: gramos.toDouble(),
      unidades: j['unidades'] == null ? null : enteroEntre(j['unidades'], 1, 100000),
      liquido: j['liquido'] == true,
      comprado: j['comprado'] == true,
    );
  }

  final String clave;
  final NombreTrilingue nombre;
  final CategoriaCompra categoria;
  final double gramos;
  final int? unidades;
  final bool liquido;
  final bool comprado;

  ProductoCompra conMarca({required bool comprado}) => ProductoCompra(
    clave: clave,
    nombre: nombre,
    categoria: categoria,
    gramos: gramos,
    unidades: unidades,
    liquido: liquido,
    comprado: comprado,
  );
}

class CompraSemana {
  const CompraSemana(this.semana, this.productos);

  factory CompraSemana.desdeJson(Map<String, Object?> j) {
    final String semana = textoAcotado(j['semana']);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(semana)) throw const FormatException('semana');
    return CompraSemana(semana, listaDe(j['productos'], 400, ProductoCompra.desdeJson));
  }

  /// El lunes de la semana, `aaaa-mm-dd`.
  final String semana;
  final List<ProductoCompra> productos;

  int get comprados => productos.where((ProductoCompra p) => p.comprado).length;
}

/// Algo que la persona anotó aquí a mano.
class ProductoPropio {
  const ProductoPropio(this.texto, {this.comprado = false});

  factory ProductoPropio.desdeJson(Map<String, Object?> j) =>
      ProductoPropio(textoAcotado(j['texto']), comprado: j['comprado'] == true);

  final String texto;
  final bool comprado;

  Map<String, Object?> aJson() => <String, Object?>{'texto': texto, 'comprado': comprado};
}
