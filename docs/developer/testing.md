# Pruebas

> **Estado:** Implementado.

`flutter test` ejecuta todas las suites; deben pasar también con otras zonas horarias (`TZ=America/Bogota`,
`Europe/Madrid`, `Pacific/Chatham`). Las pruebas fijan el idioma del sistema en español, el idioma fuente
(`test/flutter_test_config.dart`).

| Carpeta | Qué cubre |
|---|---|
| `biometrics/`, `domain/`, `chronobiology/`, `protocol/` | Fórmulas (Katch-McArdle, US Navy, MET, EMA, falsa subida, gasto adaptativo con su límite), recompensas y racha, fases del ayuno, cafeína, protocolo semanal |
| `database/`, `drift/` | DAOs, búsqueda FTS5 sin tildes, unicidad del libro de monedas, copias de ida y vuelta, migraciones desde cada esquema publicado |
| `database/sincronizacion/` | Motor y receptor con SQLite real: migración 8→9, pendientes, confirmación, aplicación, conflictos, recibos, época y validación |
| `core/network/sincronizacion/`, `core/sync/` | Sobres compartidos, límites, cliente TLS, almacén seguro simulado, descubrimiento cancelable y reconexión sin sustituir vínculos posteriores |
| `platform/enlace_ios_test.dart` | Recursos de permisos iOS, configuración del llavero y permiso Android de descubrimiento |
| `application/`, `health/`, `nutrition/` | Casos de uso: pesaje en cascada, comidas, agua, ayuno, informe, tratamientos, Health Connect, actualizaciones, semilla y menú |
| `care/`, `quit/`, `pet/` | Reglas y servicios de Cuidado, Libre y Nibi (coreografías, reacciones, respiración, tienda) |
| `features/`, `accessibility/` | Pantallas, bienvenida, navegación de cinco pestañas y pautas de accesibilidad |
| `design_system/` | Contraste AA de los 100 temas de la suite y movimiento desactivado en papel |
| `qa_audit/` | Pruebas de arquitectura ([visión general](../architecture/system-overview.md)) |
| `edge_cases/` | Respuestas nativas imposibles, Open Food Facts caído o con basura, 50 000 tramas de báscula aleatorias, texto aleatorio en tres idiomas, copias corruptas, cambios de horario, 120 días de uso imperfecto, estrés de interfaz (100 temas de la suite, texto al 200 %, 320 px, tableta) y un "mono" que toca la app al azar |

## Guardianes

`dart run tool/guardianes/todos.dart` ejecuta:

| Guardián | Comprueba |
|---|---|
| `red` | Ningún cliente de red fuera de `lib/core/network/`; ninguna conexión nativa |
| `registro` | Ningún registro en Dart ni en Kotlin |
| `secretos` | Ni claves privadas ni almacenes de firma ni configuración de herramientas de agentes |
| `i18n` | Mismas claves y marcadores en español, inglés y portugués; ninguna clave sin uso; sin emoji |
| `licencias` | Licencias permitidas y `THIRD-PARTY-NOTICES.md` al día |
| `version` | Misma versión y fecha en `pubspec.yaml`, `app_constants.dart`, `CHANGELOG.md` y `CITATION.cff` |
| `docs` | Títulos, estados, enlaces, emoticonos, rutas locales y pendientes |

## Capturas

El recorrido de V1 usa el perfil ficticio Nate y 30 días de datos de demostración.
`flutter test tool/screenshots --update-goldens --dart-define=LANG=es` genera
las vistas desde la app. Repite con `LANG=en` para inglés o `LANG=pt` para
portugués. El banco de pruebas cubre cuatro temas e incluye el selector de
100 temas, Ajustes con NB Hub y los estados de Nibi.

Para la documentación, convierte los PNG elegidos a WebP y compón el recorrido
MP4 con FFmpeg. Los pósteres muestran Inicio. Los recursos en inglés van en
`docs/assets/screenshots/`, los de español en `docs/assets/screenshots/es/` y
ambos videos en `docs/assets/video/`.

## En el teléfono

`test/protocol/informe_pdf_unicode_test.dart` comprueba la generación en español, inglés y portugués sin
avisos de glifos ausentes para acentos, subíndices, desigualdades y flechas. Con `NB_SELFCARE_QA_PDF_DIR`
apuntando a una carpeta absoluta guarda los tres informes sintéticos para renderizarlos con Poppler y revisar
visualmente su composición.
Los formatos numéricos reciben explícitamente el idioma del informe, incluso si el idioma global es distinto.

El enlace del ADR-025 tiene pruebas entre procesos con el servidor real del escritorio: `tool/qa/enlace_local.dart`
(vinculación, certificado fijado y revocación) y `tool/qa/sincronizacion_e2e_test.dart` (dos teléfonos sincronizan
a través del escritorio). Las lanza la suite del escritorio con datos sintéticos. La migración de un archivo anterior
se prueba con respaldo previo; los esquemas 1–8 permanecen inalterados.

La lógica la cubren las suites; la experiencia se comprueba con el paquete de publicación instalado (nunca con
`flutter run`) y con datos de demostración, nunca con datos reales: bienvenida desde cero, cada pestaña, escáner,
dictado, báscula si la hay, ayuno con la pantalla bloqueada, recordatorios y su botón "Hecho", Health Connect,
copia de seguridad y restauración, cambio de idioma y de tema, y actualización encima de la versión anterior.
