# La compra y las rutinas del ordenador, como acompañantes

> **Estado:** Aceptado.

## Contexto

El plan de la semana y las rutinas se arman en el ordenador, pero la compra se hace en la tienda y los ejercicios, en el
suelo del salón. Son tablas locales del escritorio: sincronizarlas ampliaría el esquema compartido.

## Decisión

* El teléfono las pide con `POST /v1/acompanante` después de cada ciclo y devuelve solo las casillas marcadas
  ([contrato](../architecture/pc-contract.md)). Un escritorio anterior responde 404 y no pasa nada.
* Lo recibido se guarda en `ui_preferences` y se lee sin conexión. Lo marcado aquí manda hasta que el escritorio lo
  confirma. Una entrega que no cumple el contrato se descarta entera.
* Se escribe solo si algo cambió: cada escritura despierta la sincronización automática.
* La lista de lo añadido a mano vive solo en el teléfono, y la pantalla sirve también sin ordenador.
* Los movimientos, sus nombres y las rutinas incluidas salen de `assets/data/movimientos.json`, generado por el
  escritorio. La figura se pinta en Dart; en papel y sin animaciones queda quieta.
* Una rutina hecha se guarda como un bloque de entrenamiento ([ADR-014](014-workout-blocks.md)): no se registran series
  ni pesos.

## Consecuencias

Editar una rutina o el plan sigue siendo cosa del ordenador.
