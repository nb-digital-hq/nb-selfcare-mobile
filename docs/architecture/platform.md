# Plataforma

> **Estado:** Implementado. Android verificado en dispositivo real; iOS sin probar.

## 1. Android

`minSdk 26` (Android 8.0), `targetSdk 36`. Publicación con R8 y firma con la clave del proyecto si existe
`android/key.properties`; sin ese archivo, Gradle firma con la clave de depuración ([empaquetado](../developer/packaging.md)).

### 1.1 Permisos

| Permiso | Para qué | Cuándo se pide |
|---|---|---|
| `BLUETOOTH_SCAN` (`neverForLocation`), `BLUETOOTH_CONNECT`; en Android 11 o anterior, `BLUETOOTH`, `BLUETOOTH_ADMIN` y ubicación | Leer la báscula | Al tocar "Pesarme" |
| `health.READ_*` y `health.WRITE_*` | Health Connect ([ADR-021](../adr/021-health-connect.md)) | Al conectar Health Connect o declarar un aparato |
| `POST_NOTIFICATIONS`, `POST_PROMOTED_NOTIFICATIONS` | Cronómetro del ayuno, recordatorios, pausas activas | Al empezar un ayuno o activar un recordatorio |
| `SCHEDULE_EXACT_ALARM` | Recordatorios a la hora exacta (sin él, con una ventana de hasta una hora) | Desde Ajustes, Permisos |
| `RECEIVE_BOOT_COMPLETED` | Reprogramar recordatorios y el ayuno tras reiniciar | Permiso normal |
| `VIBRATE` | Guiar el suelo pélvico sin mirar la pantalla | Permiso normal |
| `CAMERA` | Escáner de códigos, foto de perfil y del diario | Al abrir el escáner o la cámara |
| `RECORD_AUDIO` | Dictado de comidas con reconocimiento sin conexión | Al tocar el micrófono |
| `INTERNET` | Las dos salidas de red ([ADR-004](../adr/004-network-exit.md)) | Permiso normal |
| `REQUEST_INSTALL_PACKAGES` | Instalar una versión nueva descargada desde Acerca de | Al tocar "Instalar" |

`android:allowBackup="false"`. El manifiesto declara las acciones que exige Health Connect para abrir la política de
privacidad (`/privacidad`).

### 1.2 Código nativo (`android/app/src/main/kotlin/com/nb/selfcare/`)

| Clase | Qué hace |
|---|---|
| `MainActivity` | Canales de Flutter, permisos, ajustes, disponibilidad del dictado sin conexión, modelo del teléfono, marcador (líneas de apoyo), vibración e ícono por tema |
| `health/HealthConnectBridge` | Permisos, lecturas diarias, signos vitales declarados y escrituras |
| `notifications/FastingNotifier` | Notificación del ayuno con el cronómetro del sistema, promovida a Live Update en Android 16 ([ADR-016](../adr/016-native-fasting-timer.md)) |
| `notifications/ReminderScheduler`, `ReminderReceiver` | Recordatorios con `AlarmManager`, privados en la pantalla de bloqueo |
| `notifications/ReminderActionReceiver` | Botón "Hecho" de las tomas, que funciona con la app cerrada |
| `notifications/RescheduleReceiver` | Reprograma todo al reiniciar, al cambiar la hora o al conceder alarmas exactas |
| `notifications/MovementNudgeWorker` | Pausas activas: sin pasos en una hora (09:00 a 21:00), una invitación a moverse |
| `AppUpdater` | Entrega el APK ya verificado al instalador del sistema |

Los textos que pinta Android (canales y avisos del ayuno y de las pausas) están en `res/values`, `values-en` y
`values-pt`. Los recordatorios llevan el texto que les da Flutter en el idioma activo.

### 1.3 Canales

Todos se llaman con `callNative`, que nunca lanza: un método ausente o una respuesta de tipo inesperado devuelven
`null`.

| Canal | Uso |
|---|---|
| `com.nb.selfcare/health_connect` | Health Connect |
| `com.nb.selfcare/notifications` | Ayuno, recordatorios, pausas, acciones de las tomas |
| `com.nb.selfcare/system` | Permisos, ajustes, dictado, modelo, marcador, vibración |
| `com.nb.selfcare/app_icon` | Ícono por tema (`activity-alias` aplicado al salir de la app) |
| `com.nb.selfcare/updater` | Versión instalada, ABI e instalación |

### Enlaces de la suite NB

`MainActivity` declara un `intent-filter` `VIEW`/`BROWSABLE` con el esquema `nb-selfcare`. Flutter entrega la URI
completa al enrutador y `core/navegacion/enlace_suite.dart` la traduce a una pestaña (`comida`, `cocina` y `semana`
a Comer; `rutinas` a Cuerpo; `cuidado`, `nibi`, `ayuno`, `perfil`, `hub`); cualquier otra sección abre Hoy. Son las
rutas que NB SelfCare de escritorio devuelve a NB Spotlight según el contrato de integración 1.1 de NB Hub. 

### Puente con NB Hub Mobile

`SuitePuente.kt` es el proveedor `com.nb.selfcare.suite`, protegido por el permiso de firma
`com.nb.selfcare.permission.SUITE`. Android no aplica el permiso del manifiesto a `ContentResolver.call`, así que
`call` y `openFile` lo comprueban con `checkCallingOrSelfPermission` y `call` responde `SUITE_FORBIDDEN` y `openFile` lanza `SecurityException` antes de abrir nada
a quien no lo tenga (pruebas en `SuitePuenteTest.kt` y `test/android/suite_puente_permiso_test.dart`): solo responde a apps firmadas con un certificado de la suite (`signature|knownSigner` con `res/values/nb_suite_certs.xml`, Android 12+; cada app tiene su propia clave) (contrato de NB Hub Mobile,
`docs/architecture/suite.md`). Métodos de `call`: `contrato`, `tablero` (instantánea `nb.selfcare` que Dart entrega
por el canal `com.nb.selfcare/suite`), `destino` (siempre `local`), `orden` (`abrir` con `ruta`, `buscar`),
`consulta` (alimentos y recetas, en solo lectura, con enlaces `nb-selfcare://<vista>/<id>`) y `copias`; `openFile` sirve `copias/<nombre>` en solo lectura.
`core/services/suite_service.dart` publica el tablero al abrir y al volver a primer plano, y hace una copia
`nb.selfcare-AAAAMMDDTHHMMSSZ.nbexport` (SQLite compacto) al día como mucho, conservando cinco, para el relevo de
copias de NB Hub Mobile. Nunca se exponen tratamientos, síntomas, diario ni medidas del cuerpo.

## 2. iOS

El proyecto de `ios/` compila en la CI y se entrega como `.ipa` sin firmar, **sin probar en un dispositivo real**
([ADR-007](../adr/007-platforms-and-distribution.md)). `lib/core/platform/plataforma.dart` oculta en iOS lo que
depende de servicios de Android: Health Connect, los recordatorios programados y sus permisos, la vibración guiada,
el ícono por tema y el actualizador. Comida, Cuerpo (incluida la báscula Bluetooth), Cuidado, Nibi, el ayuno, el
diario, el escáner, el dictado y las copias de seguridad usan los mismos paquetes de Flutter en ambas plataformas.
`ios/Runner/Info.plist` declara los textos de uso de cámara, micrófono, reconocimiento de voz, Bluetooth y fotos.

El esquema `nb-selfcare` está registrado en `CFBundleURLTypes` de `Info.plist` y usa el mismo traductor de rutas.

### Playlists de NB Sound Mobile

Con «Usar playlists de NB Sound» activado (Ajustes → NB Hub, apagado de fábrica), `core/services/sound_playlists.dart`
pide por el canal `com.nb.selfcare/suite` las llamadas `playlists` y `reproducir` del contrato estable v1 de NB
Sound Mobile (`content://com.nbsound.nb_sound_mobile.suite`). El manifiesto declara
`com.nbsound.nb_sound_mobile.permission.SUITE` y el paquete en `<queries>`. Solo se reciben nombres y recuentos;
sin NB Sound el interruptor queda deshabilitado con la explicación, y `SUITE_APPS_OFF` pide activar el interruptor de
NB Sound.

### Hábito «Leer» con NB Books Mobile

Con «Contar la lectura de NB Books» activado (Ajustes → NB Hub, apagado de fábrica), `core/services/lectura_books.dart`
pide por el mismo canal la llamada `lectura` de NB Books Mobile (`content://com.nbbooks.nb_books_mobile.suite`), que
devuelve su `lectura-v1.json`: el formato que NB Books escribe en el PC (minutos de hoy, racha y meta diaria). Se
interpreta como `interpretar_lectura` del escritorio: un archivo de otro día son cero minutos y el hábito se cumple con
la meta de NB Books o, sin meta, con 10 minutos. «Leer» aparece en Mis hábitos sin marcarse a mano y cuenta en el
resumen del día y en el tablero de NB Hub. Las llamadas a otras apps van en un hilo aparte de `MainActivity`.
