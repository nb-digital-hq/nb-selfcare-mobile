/// Enlaces `nb-selfcare://` de la suite NB (contrato de integración 1.1 de NB Hub).
///
/// NB SelfCare de escritorio responde a NB Spotlight y al tablero de NB Hub con rutas
/// internas como `nb-selfcare://cocina?receta=…`; NB Hub Mobile y cualquier otra app de la
/// suite pueden abrirlas en el teléfono. Aquí se traducen a una pestaña o pantalla propia.
/// Solo se admite una lista cerrada de secciones: lo desconocido abre Hoy, nunca una ruta
/// arbitraria.
library;

/// Esquema propio de NB SelfCare en la suite.
const String esquemaSuite = 'nb-selfcare';

const Map<String, String> _secciones = <String, String>{
  '': '/hoy',
  'hoy': '/hoy',
  // El escritorio separa Comida, Cocina y Semana; aquí todo vive en Comer, y de la semana
  // llega la compra.
  'comida': '/comer',
  'cocina': '/comer',
  'semana': '/compra',
  'compra': '/compra',
  'comer': '/comer',
  'cuerpo': '/cuerpo',
  'rutinas': '/rutinas',
  'movimiento': '/rutinas',
  'cuidado': '/cuidado',
  'libre': '/libre',
  'calma': '/nibi',
  'nibi': '/nibi',
  'ayuno': '/ayuno',
  'perfil': '/perfil',
  'hub': '/ajustes/hub',
};

/// La ruta de la app para un enlace de la suite, o `null` si [uri] no es `nb-selfcare://`.
///
/// La sección viaja como anfitrión (`nb-selfcare://cuidado`) o, si quien abre el enlace lo
/// normalizó, como primer segmento de la ruta (`nb-selfcare:/cuidado`).
String? rutaDesdeEnlaceSuite(Uri uri) {
  if (uri.scheme != esquemaSuite) return null;
  final String seccion =
      (uri.host.isNotEmpty ? uri.host : (uri.pathSegments.isEmpty ? '' : uri.pathSegments.first))
          .toLowerCase();
  return _secciones[seccion] ?? '/hoy';
}
