# Marca

> **Estado:** Aplicable. El uso de las marcas está en [marcas](../legal/trademark.md).

* Logotipo: [`NB_SelfCare_Mobile.svg`](../assets/branding/NB_SelfCare_Mobile.svg) (copia de `assets/images/logo.svg`),
  un único SVG del que salen el ícono del lanzador, el adaptativo claro y oscuro, el monocromo de Android 13, una
  variante por tema y las previsualizaciones del selector (`python3 tool/gen_app_icons.py`, que necesita
  `rsvg-convert` y Pillow).
* Temas: el catálogo único de 100 temas de la suite NB Digital (`tool/temas/temas_suite.json`, generado en `lib/shared/theme/temas_suite.dart` por `tool/temas/generar_temas.mjs`): primero los diez de NB SelfCare (`selfcare_pulso_nocturno` y `selfcare_lino_carmesi` de fábrica), después el resto de la suite y al final los 30 estilos personales, más "Colores de tu fondo". Las claves del catálogo anterior se migran al leerlas; siguen dando forma a los iconos de la aplicación.
* Ícono por tema (Android): el logotipo con el acento de cualquier tema; se aplica al salir de la app.
* Tipografías: Space Grotesk para cifras y títulos y Manrope para la interfaz, empaquetadas en la app.
* Nibi: el dragón de la app, dibujado en código; su nombre lo elige la persona.
