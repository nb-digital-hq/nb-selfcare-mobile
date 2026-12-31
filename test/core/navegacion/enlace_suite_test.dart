import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/navegacion/enlace_suite.dart';

void main() {
  group('enlaces nb-selfcare:// de la suite', () {
    test('las rutas de NB Spotlight del escritorio abren su pestaña del teléfono', () {
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare://cocina?receta=avena')), '/comer');
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare://comida?alimento=12')), '/comer');
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare://rutinas?ejercicio=x')), '/rutinas');
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare://semana')), '/compra');
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare://cuidado')), '/cuidado');
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare://ayuno')), '/ayuno');
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare:/cuerpo')), '/cuerpo');
    });

    test('una sección desconocida abre Hoy y nunca una ruta arbitraria', () {
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare://')), '/hoy');
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare://onboarding')), '/hoy');
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-selfcare://ajustes/../privacidad')), '/hoy');
    });

    test('otros esquemas no son enlaces de la suite', () {
      expect(rutaDesdeEnlaceSuite(Uri.parse('/cuidado')), isNull);
      expect(rutaDesdeEnlaceSuite(Uri.parse('https://nbdigitallabs.lat/hoy')), isNull);
      expect(rutaDesdeEnlaceSuite(Uri.parse('nb-books://libro/1')), isNull);
    });
  });
}
