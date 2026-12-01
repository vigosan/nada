# Modo lectura

## Para qué

Leer un artículo en Nada sin lo que lo rodea: menús, anuncios que se cuelan, barras laterales o avisos. Es lo que hace el Lector de Safari, que WebKit no ofrece a otras apps. Vicent lo eligió de la lista de lo que le falta a Nada para ser un navegador que la gente quiera usar.

## Objetivos

- En un artículo, ⌥⌘R deja solo el título, el autor y el texto con sus imágenes, en una columna cómoda con los colores del tema de Nada.
- ⌥⌘R otra vez, o esc, devuelve la página tal cual estaba.
- También está como orden «Modo lectura» en la paleta y en el menú Ver.
- Si la página no es un artículo, no pasa nada y Nada lo dice con un aviso breve.

## No objetivos

- Leer en voz alta, guardar para leer luego, modo lectura automático por sitio, elegir tipografía o ancho desde la interfaz.

## Anti-objetivos

- Que el modo lectura rompa la página: al salir tiene que quedar igual que antes, con su scroll y sus formularios.
- Que cambie la dirección o el historial de atrás y adelante.

## Enfoques considerados

| Enfoque | A favor | En contra |
|---|---|---|
| **Readability de Mozilla, incluida como archivo, mostrada encima de la página** (elegido) | Es lo que usa Firefox: acierta en la mayoría de artículos. Encima de la página, como ⇧⌘F con el vídeo, no toca la dirección ni el historial y salir es quitar una capa. | Un archivo de terceros (Apache 2.0) que hay que actualizar a mano. |
| Extractor propio | Sin código de terceros. | Mucho más trabajo y peores resultados. |
| Cargar el artículo como página aparte | Aislado de los estilos de la página. | Rompe atrás y adelante y cambia la dirección. |

Claude propuso Readability encima de la página y Vicent lo aprobó.

## Cómo funciona

- **Extracción:** Readability trabaja sobre una copia del documento, nunca sobre el original. Si no encuentra artículo, no se muestra nada.
- **Capa:** el artículo se pinta en una capa a pantalla completa dentro de la página, aislada de sus estilos (shadow DOM) y con el scroll propio. La página de debajo no se toca, así que al salir sigue donde estaba.
- **Aspecto:** columna de unas 38 em; letra del sistema, o la `font-family` del config si la hay; colores del tema activo; tamaño que sigue al zoom de página (⌘+ y ⌘−).
- **Teclas:** ⌥⌘R alterna; esc sale. `j`, `k`, `d`, `u`, `gg`, `G` y `f` siguen funcionando dentro de la capa.
- **Seguridad:** el HTML que devuelve Readability se limpia antes de pintarlo: fuera `script`, `iframe`, `object`, `embed`, `form`, atributos `on*` y enlaces `javascript:`.
- **Idiomas:** la orden y el aviso, en inglés y español.

## Restricciones

- Readability va como archivo en el repositorio, con su versión y su licencia anotadas, y se inyecta en el mundo aislado de Nada (`.defaultClient`), no en el de la página.
- La lógica que se pueda probar (limpieza, montaje de la capa, ida y vuelta) se prueba con WKWebView en los tests, como ya hacen las teclas vim y el vídeo a toda la ventana.

## Lo que queda al constructor

- Tamaños, márgenes e interlineado exactos.
- Texto del aviso y cómo se muestra (dentro de la página o como diálogo de Nada).
