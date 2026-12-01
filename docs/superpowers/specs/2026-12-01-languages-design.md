# Nada en inglés y en español

## Para qué

Vicent quiere que más gente se plantee usar Nada. La web lo presenta en inglés y en español, pero la app solo habla español: la paleta, los menús, los ajustes, los diálogos y la página de error están escritos a mano en español en unas 97 cadenas repartidas por 15 archivos. Quien llega desde la web en inglés abre un navegador que no entiende.

## Objetivos

- Todo lo que la persona lee en Nada sale en inglés o en español.
- El idioma es el que macOS elegiría para una app que está en inglés y en español: recorre la lista de idiomas preferidos de la persona y se queda con el primero de los dos que encuentre; si no hay ninguno, inglés. Con «catalán, español, inglés» sale español, igual que los diálogos del sistema.
- Los diálogos que pone macOS o Sparkle (imprimir, elegir archivo, actualizar) salen en ese mismo idioma.
- Añadir un texto nuevo obliga a escribirlo en los dos idiomas: que falte uno no compila.

## No objetivos

- Más idiomas que inglés y español.
- Un ajuste dentro de Nada para elegir idioma. Quien quiera otro distinto al del sistema lo cambia en Ajustes del Sistema › Idioma y región › Aplicaciones.
- Traducir los nombres de las órdenes del config (`focus_left`, `split_right`) o sus claves: ya están en inglés y son parte del formato del archivo.
- Tocar el archivo de config que ya exista en un Mac. Solo cambia la plantilla que se escribe la primera vez.
- Traducir los mensajes de registro (`NSLog`). Se quedan como están.
- Buscar órdenes en la paleta por su nombre en el otro idioma.

## Anti-objetivos (fracaso aunque funcione)

- Pantallas a medias: un menú en inglés con un diálogo en español.
- Que los textos de Nada salgan en idiomas distintos con `make run` y con la app publicada en el mismo Mac. (Los diálogos de macOS bajo `make run` quedan fuera: el ejecutable suelto no declara idiomas y es solo para desarrollo.)
- Que a quien hoy usa Nada en español le cambie algún texto sin motivo.

## Enfoques considerados

| Enfoque | A favor | En contra |
|---|---|---|
| **A. Tabla de textos en Swift dentro de `NadaCore`** (elegido) | Sin archivos de recursos: funciona igual en `make run`, en los tests y en la app publicada. El compilador avisa si falta una traducción. Los tests pueden pedir un idioma concreto. Sirve tal cual a las páginas propias (error, guía de inicio), que se generan en Swift. | No es el formato de Apple: no hay editor de traducciones ni exportación para traductores. Un tercer idioma es otra tabla a mano. |
| B. Catálogo de textos de Apple (`.xcstrings`) | El estándar. Plurales, herramientas, exportación. | Comprobado en una prueba el 2026-12-01: `swift build` lo compila, pero el texto sigue el idioma del paquete principal, y el ejecutable suelto de `make run` no declara ninguno, así que sale siempre en inglés aunque el sistema esté en español. Además hay que copiar el paquete de recursos a `Nada.app` desde el `Makefile` y firmarlo. Que falte una traducción no da error. |
| C. Archivos `.strings` por idioma | Estándar y simple. | Los mismos problemas que B, con claves sin comprobar. |

Vicent dejó la elección técnica a Claude, que eligió la A (y tomó también las decisiones marcadas abajo sobre «Sin categoría», los textos de permiso y la regla de idioma): con dos idiomas y un centenar de textos, lo que más pesa es que funcione igual en todas partes y que no se pueda olvidar una traducción.

## Cómo funciona

- **Los textos** viven en `NadaCore`, en un solo sitio, cada uno con su versión en inglés y en español. Los que llevan datos (`Ir a pestaña: <título>`, `Buscar «<texto>»`) son funciones. La forma exacta la decide el constructor, con una condición: un texto sin alguno de los dos idiomas no compila.
- **El idioma** se decide una vez al arrancar con la misma regla de coincidencia que usa macOS (ver Objetivos), de modo que respete también el idioma por aplicación de Ajustes del Sistema, y se pasa a quien lo necesita. La lógica de `NadaCore` (paleta, órdenes, ajustes, página de error, plantilla del config) recibe el idioma; no lo lee de un estado global, para que los tests puedan pedir uno u otro.
- **`Info.plist`** declara que la app está en inglés y en español. Con eso macOS y Sparkle ponen sus propios diálogos en el idioma que toca, y Nada aparece en la lista de idiomas por aplicación de Ajustes del Sistema.
- **Los textos de permiso de cámara y micrófono** son la única excepción a «sin archivos de recursos»: macOS solo los traduce desde `InfoPlist.strings` dentro de la app, así que hay uno por idioma en `App/` y `make app` los copia antes de firmar.
- **«Sin categoría» es un dato, no solo un texto.** Se guarda tal cual en cada marcador y se sincroniza entre Macs, así que el valor guardado no cambia. Se traduce únicamente al mostrarlo; guardar, renombrar, comparar y sincronizar siguen usando el valor guardado. Así no aparece una segunda categoría «Uncategorized» ni se duplica entre Macs en idiomas distintos.
- **Los textos en español no cambian.** Los de hoy pasan tal cual a la tabla. Los de inglés siguen el vocabulario de la web (`web/content.ts`): «New tab», «Split right», «Close pane or tab»…

## Qué se traduce

Todo lo que se lee en pantalla o en la terminal:

- paleta: órdenes, sugerencias, marcadores, descargas, buscar en la página
- barra de menús
- ajustes y sus valores («Activadas», «Desactivadas»), y la lista de atajos
- diálogos y avisos: certificado no válido, usuario y contraseña, salir con descargas en marcha, permisos de extensiones, estado y errores de la sincronización
- página de error
- textos de permisos de cámara y micrófono del `Info.plist`
- plantilla del archivo de config (sus comentarios)
- mensajes de la orden `nada` en la terminal

Comillas: «angulares» en español, "rectas" en inglés.

## Restricciones

- Sin dependencias nuevas ni archivos de recursos, salvo los dos `InfoPlist.strings` de arriba.
- TDD. Los tests que hoy comparan textos en español siguen pasando pidiendo español; se añaden los de inglés donde el texto forme parte del comportamiento.
- Es un cambio de textos, no de comportamiento: ninguna orden, atajo ni pantalla cambia.
- Commits pequeños, uno por zona (paleta, menús, ajustes, diálogos…), cada uno compilando y con los tests en verde.

## Lo que queda al constructor

- La forma de la tabla y de cómo viaja el idioma por el código.
- El orden en que se convierten las zonas.
- Los textos en inglés que la web no tenga ya.
- Si las cadenas que hoy están en `Sources/Nada` (diálogos, sincronización, extensiones) se quedan en una tabla propia de la app o van todas a la de `NadaCore`.
