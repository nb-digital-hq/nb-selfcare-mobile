import 'dart:convert';

import 'meal_phrase_lexicon.dart';

/// Alimento y cantidad extraídos de una frase en lenguaje natural.
class ParsedMealItem {
  const ParsedMealItem({
    required this.searchTerm,
    required this.grams,
    required this.fallbackKcal,
    required this.fallbackP,
    required this.fallbackC,
    required this.fallbackF,
    this.servings,
    this.foodId,
  });

  final String searchTerm;
  final double grams;

  /// Cuántas porciones son, si la frase no dijo cuánto pesaba: entonces manda la
  /// porción del alimento del catálogo y [grams] es solo el respaldo.
  final double? servings;

  /// Alimento del catálogo con el que ya se enlazó.
  final int? foodId;

  final double fallbackKcal;
  final double fallbackP;
  final double fallbackC;
  final double fallbackF;

  /// Con otra cantidad: desde aquí manda lo que decidió la persona.
  ParsedMealItem withGrams(double grams) => ParsedMealItem(
    searchTerm: searchTerm,
    grams: grams,
    foodId: foodId,
    fallbackKcal: fallbackKcal,
    fallbackP: fallbackP,
    fallbackC: fallbackC,
    fallbackF: fallbackF,
  );

  /// Enlazado con un alimento del catálogo.
  ParsedMealItem linkedTo({required int id, required String name, required double grams}) =>
      ParsedMealItem(
        searchTerm: name,
        grams: grams,
        foodId: id,
        fallbackKcal: fallbackKcal,
        fallbackP: fallbackP,
        fallbackC: fallbackC,
        fallbackF: fallbackF,
      );
}

/// Un alimento del catálogo, con lo justo para elegirlo.
class FoodCandidate {
  const FoodCandidate({
    required this.id,
    required this.name,
    required this.isFavorite,
    required this.isEstimate,
  });

  final int id;
  final String name;
  final bool isFavorite;

  /// Es una estimación anterior de una frase, no un alimento con sus datos.
  final bool isEstimate;
}

class _Pieza {
  const _Pieza(this.raices, this.gramos, this.nombre);
  final List<String> raices;
  final double gramos;
  final String? nombre;
}

class _Plato {
  const _Plato(this.nombres, this.claves, this.gramos, this.v);
  final List<String> nombres;
  final List<String> claves;
  final double gramos;
  final List<double> v;
}

class _Categoria {
  const _Categoria(this.raices, this.gramos, this.v);
  final List<String> raices;
  final double gramos;
  final List<double> v;
}

class _Ficha {
  _Ficha(this.texto, bool portugues) : norma = _norma(texto), raiz = _raiz(texto, portugues);
  final String texto;
  final String norma;
  final String raiz;
}

final RegExp _bordes = RegExp(r'^[^\p{L}\p{N}&]+|[^\p{L}\p{N}&]+$', unicode: true);
final RegExp _noPalabra = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

const Map<String, String> _tildes = <String, String>{
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', //
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', //
  'ñ': 'n', 'ç': 'c',
};
final RegExp _conTilde = RegExp('[${_tildes.keys.join()}]');

/// En minúsculas, sin tildes y sin signos en los extremos.
String _norma(String palabra) => palabra
    .replaceAll(_bordes, '')
    .toLowerCase()
    .replaceAllMapped(_conTilde, (Match m) => _tildes[m[0]]!);

/// La raíz de una palabra: iguala singular y plural («nuez» y «nueces»,
/// «cherry» y «cherries», «pão» y «pães»). No es una palabra para mostrar.
String _raiz(String palabra, bool portugues) {
  String p = _norma(palabra);
  if (portugues && p.length > 3 && (p.endsWith('oes') || p.endsWith('aes'))) {
    return '${p.substring(0, p.length - 3)}ao';
  }
  for (final String fin in const <String>['s', 'e']) {
    if (p.length > 3 && p.endsWith(fin)) p = p.substring(0, p.length - 1);
  }
  if (p.endsWith('z')) return '${p.substring(0, p.length - 1)}c';
  if (p.endsWith('y')) return '${p.substring(0, p.length - 1)}i';
  return p;
}

List<String> _raicesDe(String texto, bool portugues) => texto
    .split(_noPalabra)
    .where((String p) => p.isNotEmpty)
    .map((String p) => _raiz(p, portugues))
    .toList();

class _Lexico {
  _Lexico(Map<String, dynamic> j, this.portugues)
    : miles = j['miles'] as String,
      conectores = _lista(j['conectores']),
      con = _lista(j['con']),
      modificadores = _lista(j['modificadores']),
      relleno = _lista(j['relleno']),
      omitir = _lista(j['omitir']),
      reemplazos = <(String, String)>[
        for (final dynamic r in j['reemplazos'] as List<dynamic>)
          ((r as List<dynamic>)[0] as String, r[1] as String),
      ],
      articulos = _lista(j['articulos']),
      de = _lista(j['de']),
      numeros = _numeros(j['numeros']),
      medio = _lista(j['medio']),
      cuarto = _lista(j['cuarto']),
      multiplos = <String, double>{
        for (final MapEntry<String, double> e in _numeros(j['multiplos']).entries)
          _raiz(e.key, portugues): e.value,
      },
      unidades = _numeros(j['unidades']),
      medidas = <String, (double, double)>{
        for (final MapEntry<String, dynamic> e in (j['medidas'] as Map<String, dynamic>).entries)
          _raiz(e.key, portugues): (_doubles(e.value)[0], _doubles(e.value)[1]),
      },
      raciones = _raices(j['raciones'], portugues),
      porRacion = _raices(j['porRacion'], portugues),
      liquidos = _raices(j['liquidos'], portugues),
      adornos = _lista(j['adornos']),
      alias = <String, String>{
        for (final MapEntry<String, dynamic> e in (j['alias'] as Map<String, dynamic>).entries)
          _raicesDe(e.key, portugues).join(' '): e.value as String,
      },
      piezas = <_Pieza>[
        for (final dynamic p in j['piezas'] as List<dynamic>)
          _Pieza(
            _raices((p as Map<String, dynamic>)['raices'], portugues),
            (p['gramos'] as num).toDouble(),
            p['nombre'] as String?,
          ),
      ],
      platos = <_Plato>[
        for (final dynamic p in j['platos'] as List<dynamic>)
          _Plato(
            _lista((p as Map<String, dynamic>)['nombres']),
            <String>[
              for (final String n in _lista(p['nombres'])) _raicesDe(n, portugues).join(' '),
            ],
            (p['gramos'] as num).toDouble(),
            _doubles(p['v']),
          ),
      ],
      categorias = <_Categoria>[
        for (final dynamic c in j['categorias'] as List<dynamic>)
          _Categoria(
            _raices((c as Map<String, dynamic>)['raices'], portugues),
            (c['gramos'] as num).toDouble(),
            _doubles(c['v']),
          ),
      ],
      corte = _lista(j['corte']),
      cabezaAlFinal = j['cabezaAlFinal'] as bool,
      juntas = <List<String>>[
        for (final String c in <String>[
          ..._lista(j['compuestos']),
          for (final dynamic p in j['platos'] as List<dynamic>)
            ..._lista((p as Map<String, dynamic>)['nombres']),
        ])
          if (_raicesDe(c, portugues) case final List<String> r when r.length > 1) r,
      ]..sort((List<String> a, List<String> b) => b.length.compareTo(a.length));

  final bool portugues;
  final String miles;
  final List<String> conectores;
  final List<String> con;
  final List<String> modificadores;
  final List<String> relleno;
  final List<String> omitir;
  final List<(String, String)> reemplazos;
  final List<String> articulos;
  final List<String> de;
  final Map<String, double> numeros;
  final List<String> medio;
  final List<String> cuarto;
  final Map<String, double> multiplos;
  final Map<String, double> unidades;
  final Map<String, (double, double)> medidas;
  final List<String> raciones;
  final List<String> porRacion;
  final List<String> liquidos;
  final List<String> adornos;
  final Map<String, String> alias;
  final List<_Pieza> piezas;
  final List<_Plato> platos;
  final List<_Categoria> categorias;
  final List<String> corte;
  final bool cabezaAlFinal;

  /// Las expresiones que no se parten aunque lleven «con» o «y», ya en raíces y
  /// de la más larga a la más corta.
  final List<List<String>> juntas;

  static List<String> _lista(dynamic v) => (v as List<dynamic>).cast<String>();
  static List<double> _doubles(dynamic v) =>
      (v as List<dynamic>).map((dynamic n) => (n as num).toDouble()).toList();
  static Map<String, double> _numeros(dynamic v) => (v as Map<String, dynamic>).map(
    (String k, dynamic n) => MapEntry<String, double>(k, (n as num).toDouble()),
  );
  static List<String> _raices(dynamic v, bool pt) =>
      _lista(v).map((String p) => _raiz(p, pt)).toList();

  _Ficha ficha(String palabra) => _Ficha(palabra.replaceAll(_bordes, ''), portugues);

  static final RegExp _cifras = RegExp(r'^\d+(?:\.\d+)?$');
  static final RegExp _conUnidad = RegExp(r'^(\d+(?:\.\d+)?)(\D.*)$');

  /// El número que dice una ficha: «2», «1.5», «1/2», «dos», «media».
  double? numero(_Ficha f) {
    final String n = f.norma;
    if (medio.contains(n)) return 0.5;
    if (cuarto.contains(n)) return 0.25;
    final double? palabra = numeros[n];
    if (palabra != null) return palabra;
    final List<String> partes = n.split('/');
    if (partes.length == 2 && partes.every(_cifras.hasMatch)) {
      final double b = double.parse(partes[1]);
      return b > 0 ? double.parse(partes[0]) / b : null;
    }
    // «1e10» no es una cantidad de comida.
    return _cifras.hasMatch(n) ? double.parse(n) : null;
  }

  /// Cantidad y unidad pegadas: «200g», «2x», «x2».
  (double, double?)? pegado(_Ficha f) {
    final String n = f.norma;
    if (n.startsWith('x')) {
      final String r = n.substring(1);
      return _cifras.hasMatch(r) ? (double.parse(r), null) : null;
    }
    final RegExpMatch? m = _conUnidad.firstMatch(n);
    if (m == null) return null;
    final double v = double.parse(m[1]!);
    if (m[2] == 'x') return (v, null);
    final double? g = unidades[m[2]];
    return g == null ? null : (v, g);
  }

  bool esMedida(_Ficha f) =>
      unidades.containsKey(f.norma) || medidas.containsKey(f.raiz) || multiplos.containsKey(f.raiz);

  bool enlace(_Ficha f) => articulos.contains(f.norma) || de.contains(f.norma);
}

/// Lector de frases de comida, 100 % local y determinista («Dos huevos y un café
/// con leche»). Aplica las mismas reglas que `frase.rs` de NB SelfCare.
abstract final class MealPhrase {
  /// Lo que se supone de un alimento del que no se sabe nada, por 100 g.
  static const List<double> generic = <double>[130, 4, 20, 3];

  static final Map<String, _Lexico> _lexicos =
      (jsonDecode(mealPhraseLexicon) as Map<String, dynamic>).map(
        (String k, dynamic v) =>
            MapEntry<String, _Lexico>(k, _Lexico(v as Map<String, dynamic>, k == 'pt')),
      );

  static _Lexico _lexico(String idioma) => _lexicos[idioma] ?? _lexicos['es']!;

  /// Lee los alimentos de una frase («200 g de pollo y una manzana»).
  static List<ParsedMealItem> parse(String texto, String idioma) {
    final _Lexico lx = _lexico(idioma);
    return _partir(
      texto,
      lx,
    ).map((List<_Ficha> t) => _leerTrozo(t, lx)).whereType<ParsedMealItem>().toList();
  }

  /// Números en cifras uniformes y separadores sueltos: «1,5 kg, pan» queda en
  /// «1.5 kg , pan».
  static String _preparar(String texto, String miles) {
    final RegExp entreCifras = RegExp(r'(?<=[0-9])([.,])(?=[0-9])');
    final RegExp tres = RegExp(r'^[0-9]{3}(?![0-9])');
    return texto
        .replaceAllMapped(entreCifras, (Match m) {
          return m[1] == miles && tres.hasMatch(texto.substring(m.end)) ? '' : '\u0001';
        })
        .replaceAll(RegExp('[,;\n.+]'), ' , ')
        .replaceAll('\u0001', '.')
        .replaceAll('½', ' 1/2 ')
        .replaceAll('¼', ' 1/4 ')
        .replaceAll('¾', ' 3/4 ')
        .replaceAll('&', ' & ')
        .replaceAll(RegExp('[()]'), ' ');
  }

  static bool _empiezaCon(List<_Ficha> fichas, int desde, List<String> raices) {
    if (fichas.length - desde < raices.length) return false;
    for (int i = 0; i < raices.length; i++) {
      if (fichas[desde + i].raiz != raices[i]) return false;
    }
    return true;
  }

  /// Parte la frase en un trozo por alimento. `null` marca una coma.
  static List<List<_Ficha>> _partir(String texto, _Lexico lx) {
    final _Ficha coma = _Ficha('', false);
    final List<_Ficha> fichas = <_Ficha>[
      for (final String p in _preparar(texto, lx.miles).split(RegExp(r'\s+')))
        if (p == ',') coma else if (lx.ficha(p) case final _Ficha f when f.norma.isNotEmpty) f,
    ];
    for (final (String de, String a) in <(String, String)>[
      for (final String o in lx.omitir) (o, ''),
      ...lx.reemplazos,
    ]) {
      final List<String> raices = _raicesDe(de, lx.portugues);
      for (int i = 0; i < fichas.length; i++) {
        if (_empiezaCon(fichas, i, raices)) {
          fichas.replaceRange(i, i + raices.length, <_Ficha>[if (a.isNotEmpty) lx.ficha(a)]);
          i--;
        }
      }
    }

    final List<List<_Ficha>> trozos = <List<_Ficha>>[<_Ficha>[]];
    int i = 0;
    while (i < fichas.length) {
      final _Ficha f = fichas[i];
      final List<String>? junta = lx.juntas
          .where((List<String> j) => _empiezaCon(fichas, i, j))
          .firstOrNull;
      if (junta != null) {
        trozos.last.addAll(fichas.sublist(i, i + junta.length));
        i += junta.length;
        continue;
      }
      final _Ficha? sigue = i + 1 < fichas.length ? fichas[i + 1] : null;
      bool corta = identical(f, coma);
      if (!corta && lx.conectores.contains(f.norma)) {
        // «dos y media», «un kilo y medio de papa», «una arepa y media».
        bool mitad = sigue != null && lx.medio.contains(sigue.norma);
        if (mitad) {
          final bool trasCantidad =
              i > 0 && (lx.numero(fichas[i - 1]) != null || lx.esMedida(fichas[i - 1]));
          final _Ficha? luego = i + 2 < fichas.length ? fichas[i + 2] : null;
          mitad =
              trasCantidad ||
              luego == null ||
              identical(luego, coma) ||
              lx.conectores.contains(luego.norma) ||
              lx.con.contains(luego.norma) ||
              lx.de.contains(luego.norma);
        }
        if (mitad) {
          trozos.last.add(lx.ficha('&'));
          i++;
          continue;
        }
        corta = true;
      } else if (!corta) {
        corta =
            lx.con.contains(f.norma) && !(sigue != null && lx.modificadores.contains(sigue.norma));
      }
      if (corta) {
        trozos.add(<_Ficha>[]);
      } else {
        trozos.last.add(f);
      }
      i++;
    }
    return trozos;
  }

  /// Lee un trozo: cantidad, medida y nombre.
  static ParsedMealItem? _leerTrozo(List<_Ficha> fichas, _Lexico lx) {
    // «y media» que vino con el trozo.
    double suma = 0;
    final int union = fichas.indexWhere((_Ficha f) => f.norma == '&');
    if (union >= 0 && union + 1 < fichas.length && lx.medio.contains(fichas[union + 1].norma)) {
      fichas.removeRange(union, union + 2);
      suma = 0.5;
    }
    bool sobra(_Ficha f) => lx.relleno.contains(f.norma);

    int i = 0;
    double? cantidad;
    double? peso;
    (double, double)? medida;
    for (; i < fichas.length; i++) {
      final _Ficha f = fichas[i];
      if (peso != null || medida != null) {
        if (!lx.enlace(f)) break;
        continue;
      }
      final double? n = lx.numero(f);
      final (double, double?)? junto = cantidad == null ? lx.pegado(f) : null;
      if (n != null) {
        // «1 1/2» suma; «half a cup» conserva la mitad.
        cantidad = cantidad == null
            ? n
            : f.norma.contains('/')
            ? cantidad + n
            : cantidad * n;
      } else if (junto != null) {
        cantidad = junto.$1;
        peso = junto.$2;
      } else if (lx.multiplos[f.raiz] case final double m) {
        cantidad = (cantidad ?? 1) * m;
      } else if (cantidad != null && lx.unidades.containsKey(f.norma)) {
        peso = lx.unidades[f.norma];
      } else if (lx.medidas.containsKey(f.raiz)) {
        medida = lx.medidas[f.raiz];
      } else if (lx.raciones.contains(f.raiz) || f.norma == 'x') {
        cantidad ??= 1;
      } else if (!lx.enlace(f)) {
        if (!sobra(f)) break;
        // «a las 8 comí pollo»: ese 8 no era una cantidad.
        cantidad = null;
      }
    }
    final List<_Ficha> nombre = fichas.sublist(i);

    // La cantidad detrás: «arroz 150 g», «huevos x2».
    if (cantidad == null && peso == null && medida == null && nombre.length > 1) {
      final (double, double?)? junto = lx.pegado(nombre.last);
      final double? n = lx.numero(nombre.last);
      if (junto != null) {
        cantidad = junto.$1;
        peso = junto.$2;
        nombre.removeLast();
      } else if (n != null) {
        cantidad = n;
        nombre.removeLast();
      } else if (nombre.length > 2) {
        final double? v = lx.numero(nombre[nombre.length - 2]);
        final double? g = lx.unidades[nombre.last.norma];
        if (v != null && g != null) {
          cantidad = v;
          peso = g;
          nombre.length -= 2;
        }
      }
    }
    nombre.removeWhere((_Ficha f) => lx.adornos.contains(f.norma));
    while (nombre.isNotEmpty && (lx.enlace(nombre.last) || sobra(nombre.last))) {
      nombre.removeLast();
    }
    if (nombre.isEmpty) return null;
    final String cabeza = nombre.first.raiz;
    final String clave = nombre.map((_Ficha f) => f.raiz).join(' ');

    final _Plato? plato = lx.platos.where((_Plato p) => p.claves.contains(clave)).firstOrNull;
    final _Pieza? pieza = lx.piezas.where((_Pieza p) => p.raices.contains(cabeza)).firstOrNull;
    final _Categoria? categoria = lx.categorias
        .where((_Categoria c) => nombre.any((_Ficha f) => c.raices.contains(f.raiz)))
        .firstOrNull;

    // Sin decir cuántas, «almendras» es un puñado y no una sola.
    final double racion =
        plato?.gramos ??
        (pieza != null && pieza.gramos >= 30 ? pieza.gramos : null) ??
        categoria?.gramos ??
        100;
    final double cuantas = (cantidad ?? 1) + suma;
    double gramos = cuantas * racion;
    double? raciones;
    if (peso != null) {
      gramos = cuantas * peso;
    } else if (medida != null && !lx.porRacion.contains(cabeza)) {
      gramos = cuantas * (lx.liquidos.contains(cabeza) ? medida.$1 : medida.$2);
    } else if (pieza != null && plato == null && (cantidad != null || suma > 0)) {
      gramos = cuantas * pieza.gramos;
    } else {
      raciones = cuantas;
    }
    // «0 g de arroz» no es una comida; lo enorme es un error de dictado.
    if (!gramos.isFinite || gramos <= 0) return null;

    final List<double> v = plato?.v ?? categoria?.v ?? generic;
    return ParsedMealItem(
      searchTerm:
          plato?.nombres.first ??
          lx.alias[clave] ??
          (nombre.length == 1 ? pieza?.nombre : null) ??
          nombre
              .map((_Ficha f) => f.texto.replaceAll(RegExp(r'[^\p{L}\p{N}-]', unicode: true), ''))
              .join(' '),
      grams: gramos.clamp(1.0, 5000.0),
      servings: raciones,
      fallbackKcal: v[0],
      fallbackP: v[1],
      fallbackC: v[2],
      fallbackF: v[3],
    );
  }

  /// El alimento del catálogo que mejor corresponde a [termino], si hay alguno.
  ///
  /// Tiene que llevar todas sus palabras. Entre varios gana el que se llama
  /// igual, luego el que *es* eso («Leche entera» y no «Café con leche» para
  /// «leche») y luego el favorito.
  static int? pick(String termino, List<FoodCandidate> candidatos, String idioma) {
    final _Lexico lx = _lexico(idioma);
    int? buscar(String texto) {
      final (List<String> pedido, String? cabeza) = _palabras(texto, lx);
      if (cabeza == null) return null;
      double puntosMejor = double.negativeInfinity;
      int? mejor;
      for (final FoodCandidate c in candidatos) {
        final (List<String> nombre, String? suya) = _palabras(c.name, lx);
        if (!pedido.every(nombre.contains)) continue;
        final double puntos =
            -0.1 * nombre.length +
            (nombre.length == pedido.length ? 4 : 0) +
            (suya == cabeza ? 3 : 0) +
            (c.isFavorite ? 2 : 0) -
            (c.isEstimate ? 1 : 0);
        if (puntos > puntosMejor || (puntos == puntosMejor && c.id < mejor!)) {
          puntosMejor = puntos;
          mejor = c.id;
        }
      }
      return mejor;
    }

    final int? directo = buscar(termino);
    if (directo != null) return directo;
    // «papa con sal» no está; «papa», sí.
    final List<String> v = termino.split(RegExp(r'\s+'));
    final int corte = v.indexWhere((String p) => lx.corte.contains(_norma(p)));
    return corte > 0 ? buscar(v.take(corte).join(' ')) : null;
  }

  /// Las raíces de un nombre, sin enlaces, y cuál de ellas dice qué es.
  static (List<String>, String?) _palabras(String nombre, _Lexico lx) {
    final List<String> v = <String>[];
    final List<String> principal = <String>[];
    bool cortado = false;
    for (final String trozo in nombre.split(RegExp(r'\s+'))) {
      if (trozo.startsWith('(') || trozo.startsWith('/') || lx.corte.contains(_norma(trozo))) {
        cortado = v.isNotEmpty;
      }
      for (final String p in trozo.split(_noPalabra)) {
        final String n = _norma(p);
        if (n.isEmpty || lx.de.contains(n) || lx.articulos.contains(n) || lx.corte.contains(n)) {
          continue;
        }
        final String r = _raiz(p, lx.portugues);
        if (!cortado) principal.add(r);
        v.add(r);
      }
      if (trozo.endsWith(',')) cortado = true;
    }
    return (v, lx.cabezaAlFinal ? principal.lastOrNull : principal.firstOrNull);
  }
}
