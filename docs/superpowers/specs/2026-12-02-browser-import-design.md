# Importar desde otro navegador

## Para qué

Quien llega a Nada empieza sin nada suyo: ni marcadores ni historial, así que ⌘K no sugiere nada y cambiar de navegador cuesta. Vicent lo eligió de la lista de lo que le falta a Nada para que la gente se proponga usarlo.

## Objetivos

- Importar marcadores e historial de Chrome, Brave, Edge, Arc y Safari.
- Una orden por navegador encontrado en este Mac: «Importar de Chrome», «Importar de Safari»…
- Cada carpeta de marcadores pasa a ser una categoría de Nada, con su ruta («Trabajo › Clientes»). Lo que está suelto en la raíz va a una categoría con el nombre del navegador. La lista de lectura de Safari va a «Lista de lectura».
- El historial se suma al de Nada (hasta su límite de 5000 páginas, las más recientes) para que ⌘K sugiera desde el primer día.
- Importar dos veces no duplica nada: un marcador cuya dirección ya existe no se toca, y en el historial se queda el mayor número de visitas y la visita más reciente.
- Al terminar, Nada dice cuántos marcadores y páginas ha traído.
- La guía de inicio, en su último paso, recuerda la orden si encuentra otro navegador.

## Safari

Vicent eligió leer Safari directamente (marcadores e historial). macOS protege su carpeta, así que Nada necesita «Acceso total al disco». Si no lo tiene, Nada lo explica y ofrece abrir Ajustes del Sistema en ese apartado; al concederlo y repetir la orden, importa.

## No objetivos

- Contraseñas (cifradas por cada navegador; el camino es 1Password o Bitwarden).
- Pestañas abiertas y sesiones (formato binario interno de Chromium).
- Las pestañas fijadas y espacios de Arc (`StorableSidebar.json`): en este Mac no hay datos de Arc con los que probarlo. Arc se importa como cualquier Chromium.
- Firefox: no está instalado aquí y no se puede probar.
- Perfiles de Chromium distintos de `Default`.

## Enfoques

| Enfoque | A favor | En contra |
|---|---|---|
| **Leer los archivos de cada navegador** (elegido) | Sin pasos para la persona, trae historial. | Formatos internos que pueden cambiar; Safari pide Acceso total al disco. |
| Pedir un archivo exportado (HTML de marcadores) | Formato estándar, sin permisos. | Solo marcadores y obliga a exportar a mano. |

## Cómo

- `NadaCore/BrowserImport.swift`: lectura de los marcadores (JSON de Chromium, plist de Safari), del historial (SQLite, abierto en solo lectura e `immutable` para no tocar la base del otro navegador aunque esté abierto) y la mezcla sin duplicados. Todo con tests sobre archivos de prueba.
- Fechas: Chromium cuenta microsegundos desde 1601; Safari, segundos desde 2001.
- La app añade un módulo con las órdenes de importación y el aviso de Acceso total al disco.
- Lo importado se guarda como lo propio: el historial entra también en las visitas de este Mac, así que la sincronización lo lleva a los demás.

## Decisiones tras la revisión

- Lo importado cuenta como visto en el momento de importar (las visitas se conservan). Si no, la sincronización lo borraba al aplicar un borrado de historial anterior en cualquier Mac.
- Limitación conocida: si se importa el mismo navegador en varios Macs con la sincronización activa, sus visitas se suman entre Macs, porque la sincronización suma las visitas de cada Mac. Evitarlo exige separar lo importado en la sincronización; queda pendiente.
- Safari: no se comprueba el permiso por adelantado. Se intenta leer y un error de permiso lleva al aviso de Acceso total al disco; si Safari no tiene archivos, no hay nada que importar.

