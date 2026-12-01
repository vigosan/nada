# Guía del primer arranque

## Para qué

Nada no tiene interfaz visible: ni barra de direcciones ni botones. Quien lo abre por primera vez ve una ventana vacía con la paleta y nada le dice qué es ⌘K, que existen los paneles o que `f` pulsa enlaces. Vicent quiere que un usuario nuevo **entienda fácilmente cómo funciona**, y que lo aprenda usando las teclas correctas, no leyendo una lista.

Éxito: al acabar el primer minuto, alguien que no conocía Nada ha abierto una página, ha partido la ventana, se ha movido entre paneles y ha pulsado un enlace sin ratón, todo con sus manos.

## Objetivos

- En el primer arranque se abre una guía de seis pasos, uno en pantalla cada vez.
- Cada paso se cumple haciendo la acción real en el navegador real. No hay botón «siguiente».
- Se puede saltar en cualquier momento y repetir cuando se quiera desde la paleta.
- Dura alrededor de un minuto.

## No objetivos

- Importar marcadores, historial o sesiones de otros navegadores.
- Proponer Nada como navegador por defecto, pedir permisos o configurar nada.
- Enseñar todos los atajos. El resto sigue en la paleta y en Ajustes › Atajos de teclado.
- Pistas o consejos fuera de la guía mientras se navega.
- Introducir el mecanismo de idiomas: eso es el proyecto «Idiomas», que va antes (ver Restricciones).

## Anti-objetivos (fracaso aunque funcione)

- Que la guía aparezca a quien ya usa Nada al actualizar.
- Que alguien quede atrapado: sin forma clara de salir, o con un paso que no avanza.
- Que la guía simule acciones. Si enseña ⌘D, la ventana se parte de verdad.
- Que deje algo encima de las páginas una vez terminada o saltada. Nada sigue sin tener nada.

## Enfoques considerados

| Enfoque | A favor | En contra |
|---|---|---|
| **A. Lección guiada que solo avanza al pulsar la tecla** (elegido) | Se aprende haciendo, en el navegador real. Un minuto y ya sabes manejarlo. | La guía tiene que enterarse de lo que hace la persona. Es la que más trabajo lleva. |
| B. Pistas en una esquina mientras navegas | No interrumpe. | Fácil de ignorar, y pone algo encima de la página, justo lo que Nada promete no hacer. |
| C. Página de bienvenida con los atajos | Barata. | Es leer en vez de hacer, y es lo que ya ofrece la web. |

Vicent eligió la A.

## Aspecto

Vicent eligió, sobre maquetas, **teclas grandes** para los pasos y la **lista completa** como pantalla final. Las maquetas están en `.superpowers/brainstorm/80783-1796148190/content/guia-estilos.html` (opciones A y C).

Cada paso:

```
        ┌─────┐ ┌─────┐
        │  ⌘  │ │  D  │        teclas dibujadas como teclas
        └─────┘ └─────┘

     Parte la ventana en dos           una frase
  Dos páginas a la vez, como en        una línea de apoyo
          tu terminal.

           ● ● ○ ○ ○ ○                 progreso

         esc para saltar
```

El pie cambia según dónde esté el foco: «esc para saltar» con el foco en la guía, y «⌘K › Saltar la guía» cuando está en otro panel.

- Colores, fuente y tema: los del tema activo de Nada (claro u oscuro), no fijos.
- Al pulsar la tecla, la tecla dibujada se hunde en ese instante, sin esperar a que termine la acción. Luego entra el paso siguiente.
- Movimiento sobrio: transición corta y sin rebote. Con «Reducir movimiento» activado en el sistema, un fundido simple.

Pantalla final (paso 6): los seis atajos en lista, los cinco hechos marcados y el último resaltado.

```
  ✓ Abrir la paleta                 ⌘K
  ✓ Partir la ventana               ⌘D
  ✓ Abrir una dirección             ↵
  ✓ Pulsar un enlace sin ratón      f
  ✓ Moverse entre paneles           ⌥⌘←
    Cerrar esta guía                ⌘W
```

## Los seis pasos

La guía vive en un panel y se queda a la izquierda; la persona practica en el panel de al lado. El orden sale de cómo se comporta Nada hoy: ⌘D ya abre la paleta en el panel nuevo, así que el paso 3 llega solo.

| # | Tecla | Qué pasa de verdad | Se cumple cuando |
|---|---|---|---|
| 1 | ⌘K | Se abre la paleta sobre la guía | La paleta se abre |
| 2 | ⌘D | La ventana se parte; la guía queda a la izquierda y la paleta se abre en el panel nuevo | Existe un segundo panel (también vale partir hacia abajo con ⇧⌘D) |
| 3 | escribir una dirección y ↵ | La página carga a la derecha | El panel de práctica empieza a cargar una dirección |
| 4 | `f` y la etiqueta | Salen las etiquetas sobre los enlaces de esa página y, al escribir una, se pulsa ese enlace | Se pulsa un enlace con su etiqueta |
| 5 | ⌥⌘← | El foco vuelve al panel de la guía | El panel de la guía tiene el foco, se llegue como se llegue |
| 6 | ⌘W | Se cierra el panel de la guía y la página queda a ventana completa | (fin) |

Decisiones de Claude, corregibles:

- **⌘W sustituye a ⌘T** respecto a lo hablado al principio. Con ⌘T la guía se quedaría en otra pestaña y el final no se vería; ⌘W cierra la lección enseñando a cerrar y deja a la persona con su página.
- **El paso 3 sugiere una dirección** (`nada.vicent.io`) pero vale cualquiera, también una búsqueda.
- **La guía nunca se sustituye por una página.** Si con el foco en el panel de la guía se abre una dirección (por ejemplo, en el paso 1 alguien escribe y pulsa ↵), se abre en un panel al lado, como hace `v` con un enlace, y los pasos 2 y 3 se dan por hechos.
- **Tolerante con el orden.** Si la persona hace la acción de un paso posterior, la guía salta hasta ahí en vez de quedarse esperando.
- **El paso refleja lo que hay en la ventana.** Si se cierra el panel de práctica antes de terminar, la guía vuelve al paso 2. Es el único caso en que retrocede.
- **El paso 4 tiene dos tiempos:** primero «pulsa `f`» y, con las etiquetas a la vista, «escribe las letras de un enlace». Si las etiquetas se cierran sin elegir, vuelve al primero. Al entrar en el paso 4 la guía quita el foco de cualquier campo de texto de la página de práctica, porque con el cursor en un campo (el buscador de Google, por ejemplo) `f` escribe una f y no saca etiquetas.
- **La tecla del paso 5 apunta hacia la guía:** ⌥⌘← si se partió a la derecha, ⌥⌘↑ si se partió hacia abajo.
- **Al terminar o saltar, la guía quita las etiquetas** que hubiera a la vista en el panel de práctica.
- **Las teclas que se dibujan son las de los atajos actuales**, no fijas, para que la guía repetida no mienta a quien los ha cambiado. Un paso cuya acción no tiene atajo, o el de `f` con las teclas vim desactivadas, se omite.
- **Sin red**, el paso 3 se cumple igual (la página de error cuenta) y el 4 funciona sobre su enlace «Reintentar».

## Cuándo aparece

- **Primer arranque:** solo si no hay sesión guardada ni historial y la guía no se ha mostrado nunca en este Mac. Se marca como mostrada en cuanto aparece, se complete o no. Quien actualiza desde una versión anterior tiene sesión o historial, así que no la ve.
- **Repetir:** orden «Guía de inicio» en la paleta. Abre la guía en una pestaña nueva desde el paso 1.
- **Saltar:** hay tres formas, para que siempre haya una a mano. Esc con el foco en la guía; la orden «Saltar la guía» en la paleta, que solo existe mientras la guía está abierta y vale desde cualquier panel; y cerrar el panel de la guía con ⌘W. Las tres cierran el panel de la guía y dejan lo demás como esté; si la guía era lo único abierto, queda la paleta abierta como en un arranque normal. El esc que cierra la paleta o las etiquetas de `f` no cuenta como saltar.
- No aparece en ventanas privadas ni se guarda en la sesión: al reabrir Nada, la guía no vuelve.

## Restricciones

- Textos en español e inglés según el idioma del sistema, con el mecanismo que deje el proyecto «Idiomas». **Este proyecto se planifica y se construye después de aquel**: a día de hoy «Idiomas» no tiene diseño escrito, y de él depende cómo se busca un texto desde `NadaCore` y desde una página propia. No hay que planificar esta guía hasta que exista ese diseño.
- La lógica de pasos (qué paso toca, qué acción lo cumple, saltos, omisiones) va en `NadaCore` con sus tests, como el resto de la lógica del navegador. Se desarrolla con TDD.
- Sin dependencias nuevas.

## Lo que queda al constructor

- Cómo se dibuja la guía (página propia cargada como la de error, o vista nativa) y cómo recibe los avisos de avance.
- Cómo se entera la guía de que las etiquetas de `f` se han mostrado.
- Dónde se coloca el texto del paso para que la paleta abierta no lo tape.
- Los textos exactos de cada paso, en el tono de la web de Nada.
- Tiempos y curvas concretas de la animación.
