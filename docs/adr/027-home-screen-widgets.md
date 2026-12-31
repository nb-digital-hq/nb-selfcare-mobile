# Widgets de inicio que no abren la base

> **Estado:** Aceptado.

## Contexto

El agua, el ayuno y las tomas se consultan muchas veces al día. Un widget debe responder con la app cerrada, sin un
motor de Flutter en segundo plano y sin dos programas escribiendo en la misma base.

## Decisión

* Dart decide qué dice cada widget, ya traducido y con el tema activo, y lo entrega como JSON
  (`lib/features/widgets/widgets_inicio.dart`). Android solo lo pinta (`widget/Widgets.kt`).
* Un botón **apunta** lo pulsado con su hora en la misma cola que el «Hecho» de los avisos
  ([ADR-022](022-medication-reminders.md)). El widget lo suma al instante; la app lo aplica al abrirse, o en el momento si está viva.
* El día se calcula en Android: a medianoche el agua vuelve a cero y salen las tomas del día nuevo aunque la app no se abra.
* El ayuno usa el cronómetro del sistema. Empezarlo abre la app, que es donde se comprueban los avisos de seguridad.

## Alternativas descartadas

Un motor de Flutter en segundo plano (memoria y batería) y escribir en SQLite desde Kotlin (dos copias de las reglas).

## Consecuencias

El widget de tomas muestra nombres de medicamentos en la pantalla de inicio: lo pone la persona, y los avisos siguen
siendo discretos. En iOS no hay widgets.
