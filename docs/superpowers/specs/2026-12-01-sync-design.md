# Sincronizar Nada entre Macs

## Para qué

Vicent usa Nada en varios Macs y quiere que lo que configura en uno aparezca en los demás sin hacer nada: atajos, tema, marcadores, historial, extensiones y preferencias. Hoy cada Mac guarda lo suyo por separado y no hay sincronización.

## Objetivos

- Lo que se cambia en un Mac aparece en los otros sin intervención, en lo que tarde iCloud Drive (de segundos a pocos minutos).
- Se sincroniza:
  - `~/.config/nada/config` y los temas de `~/.config/nada/themes/`
  - marcadores, con sus categorías, renombrados y borrados
  - historial, para que ⌘K sugiera en un Mac lo visitado en otro
  - lista de extensiones instaladas (instalar o quitar en un Mac se replica en los demás)
  - preferencias guardadas en UserDefaults: `search.engine`, `adblock.disabled`, `vimkeys.disabled`
  - zoom por sitio
- Funciona sin cuenta, sin servidor y sin cambiar la firma de la app.

## No objetivos

- Pestañas abiertas (`session.json`), sesiones iniciadas, cookies y datos de las webs.
- Descargas.
- Datos internos de cada extensión: cada Mac inicia sesión en 1Password o Bitwarden por su cuenta.
- Tiempo real, cifrado propio (se confía en iCloud), interfaz para resolver conflictos, iPhone o iPad.

## Anti-objetivos (fracaso aunque funcione)

- Perder marcadores. En especial: un Mac nuevo o vacío que se une **nunca** puede borrar lo que tienen los demás.
- Que iCloud genere copias en conflicto («bookmarks 2.json»).
- Que la sincronización falle en silencio. Si no puede leer o escribir la carpeta, tiene que verse.

## Enfoques considerados

| Enfoque | A favor | En contra |
|---|---|---|
| **A. Carpeta compartida con un archivo por Mac** (elegido) | Nunca escriben dos Macs el mismo archivo, así que no hay conflictos de iCloud. Sin cuenta ni firma especial. Vale para Dropbox o Syncthing cambiando la ruta. | Va al ritmo de iCloud Drive. Los borrados hay que guardarlos como marcas. |
| B. CloudKit | Cambios casi al instante y registro a registro. | Hay que añadir permisos de iCloud a la firma y al proceso de publicación, y es bastante más código. No se puede probar con `make run`. |
| C. Mover los JSON actuales a iCloud Drive | Trivial. | Si dos Macs están abiertos, el último que guarda pisa al otro y aparecen copias en conflicto. El historial lo provocaría a diario. |

Vicent eligió la A.

## Diseño

### Carpeta y archivos

- Por defecto: `~/Library/Mobile Documents/com~apple~CloudDocs/Nada/` (iCloud Drive).
- La sincronización se activa o desactiva desde la fila «Sincronización» de Ajustes, y eso se guarda en UserDefaults de cada Mac (`sync.disabled`), **no** en `config`. Si estuviera en `config`, desactivarla en un Mac la desactivaría en todos. *(Decisión del diseñador.)* La ruta de la carpeta es fija: iCloud Drive.
- Cada Mac se identifica por el UUID de hardware (`IOPlatformUUID`) y escribe **solo** `<uuid>.json`. Dentro va también el nombre del equipo, para mostrarlo. No se usa un UUID guardado en UserDefaults porque el Asistente de Migración lo copiaría a otro Mac, y dos Macs acabarían escribiendo el mismo archivo. *(Decisión del diseñador.)*
- Cada Mac lee todos los `*.json` de la carpeta, incluido el suyo.

### Qué hay en el archivo de cada Mac

Cada dato sincronizado lleva la fecha de su último cambio (`modified`). Los borrados se guardan como marcas (`deleted: true`) con su fecha.

- `config`: texto completo + `modified`
- `themes`: por nombre de archivo → texto + `modified` + `deleted`
- `bookmarks`: por URL → título, categoría, `modified`, `deleted`
- `preferences`: por clave → valor + `modified`
- `extensions`: por ID de la Chrome Web Store → `installed` (sí/no) + `modified`
- `zoom`: por host → factor + `modified`
- `history`: **solo las visitas de este Mac**, por URL → título, visitas, última visita
- `historyCleared`: fecha del último «Borrar historial» en cualquier Mac

### Cómo se juntan

- **Todo menos el historial:** se queda el valor con el `modified` más reciente, mirando todos los archivos. Cada Mac escribe el resultado ya juntado, así que un cambio sigue llegando aunque el Mac que lo hizo esté apagado.
- **Historial:** por URL se suman las visitas de todos los Macs, y la última visita y el título salen del archivo con la visita más reciente. Las entradas anteriores a `historyCleared` (el valor más reciente de todos los archivos) se ignoran, y cada Mac borra las suyas. El límite de 5000 entradas se aplica al resultado.
- **Detectar cambios locales:** el módulo de sincronización guarda una foto del último estado sincronizado. Al escribir, compara el estado actual con esa foto y pone la fecha actual a lo que haya cambiado. Así no hay que tocar cada sitio que modifica marcadores o preferencias. Algo que nunca estuvo en la foto y no está en local **no** se toma como borrado. Esto evita que un Mac vacío borre nada.
- **Primera vez en un Mac con datos:** los marcadores y el historial locales entran con la fecha de ese momento. El resultado es la unión de lo que tienen todos los Macs, y si una misma URL está en los dos, gana el cambio más reciente. Con los datos de un solo valor (config, temas, preferencias, zoom) la regla cambia: **solo entra con la fecha de ese momento lo que difiere del valor por defecto**. Un `config` igual a `Config.template` o una preferencia sin guardar en UserDefaults entran con fecha 0, así que pierden frente a cualquier otro Mac. Sin esto, un Mac recién instalado reiniciaría la config y las preferencias de todos. *(Decisión del diseñador.)*

### Cuándo lee y escribe

- **Escribe** después de cada cambio local, esperando 2 s para agrupar cambios seguidos, como `saveHistorySoon`. También al cerrar la app.
- **Lee** al arrancar, cuando la app pasa a primer plano y cuando cambia la carpeta.
- Si un archivo de otro Mac está en iCloud pero aún no se ha descargado (aparece como `.<nombre>.json.icloud`), hay que pedir la descarga con `FileManager.startDownloadingUbiquitousItem(at:)` y leerlo cuando llegue.

### Aplicar lo recibido

- **Config y temas:** `config` se sincroniza como texto entero, incluidas las líneas de ventana (`fullscreen`, `maximize`…) y `remote-control`. Los archivos incluidos con `config-file` fuera de `~/.config/nada/` no se sincronizan. *(Decisión del diseñador.)* Se reescribe el archivo local y se recarga la config (como hace la acción `reloadConfig`).
- **Marcadores, historial y zoom:** se actualiza `Library` y se guarda en sus JSON locales, que siguen siendo la copia de trabajo.
- **Preferencias:** se escriben en UserDefaults y los módulos tienen que releerlas. Ahora las cachean al arrancar.
- **Extensiones:** se instalan las que faltan y se quitan las marcadas como quitadas, **sin preguntar**, porque ya se aprobaron en el otro Mac (decisión de Vicent). Hace falta un camino de instalación y otro de borrado sin diálogo, que reutilicen la descarga de `install(identifier)` y funcionen aunque no haya ninguna ventana abierta. Solo se sincronizan las extensiones cuyo nombre de carpeta es un ID de la Chrome Web Store, y en cada Mac se instala la versión actual de la tienda.

### Ver que funciona

En Ajustes (⌘K › Ajustes) aparece una fila «Sincronización» con su estado: «iCloud · hace 2 min», «Desactivada» o el error («No se puede escribir en …»). Los errores también van a `NSLog`.

## Pruebas

Toda la lógica de juntar, detectar cambios y marcar borrados va en `NadaCore` como funciones puras, con tests de Swift Testing al estilo de `BookmarksTests`. Escenarios obligatorios:

- Un Mac vacío que se une no borra nada.
- Un borrado en un Mac se propaga y no revive con un archivo viejo de otro.
- Renombrar una categoría se propaga.
- Las visitas se suman entre Macs.
- «Borrar historial» limpia también lo de los otros Macs.
- Gana el cambio más reciente.

## Decisiones que quedan al constructor

- Cómo vigilar la carpeta: `NSFilePresenter`, `DispatchSource` o `NSMetadataQuery`.
- El formato exacto del JSON y los nombres de los tipos.
- Un zoom que vuelve a 1 se guarda como marca de borrado de ese host.
- El historial propio de cada Mac va separado del `history.json` juntado, para no contar dos veces las visitas.
- Si las marcas de borrado se limpian alguna vez. Por ahora pueden quedarse para siempre, porque ocupan poco.
