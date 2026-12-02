# Permisos de sitios

## Para qué

Hoy Nada pregunta por la cámara y el micrófono cada vez que una web los pide: en cada videollamada. Vicent eligió los permisos de la lista de lo que le falta a Nada para ser un navegador que la gente quiera usar.

## Objetivos

- Recordar por sitio (origen: esquema, host y puerto) lo que se responde a cámara y micrófono, tanto permitir como no permitir. La próxima vez no se pregunta.
- El aviso ofrece tres respuestas: «Permitir», «Permitir esta vez» (no se guarda) y «No permitir».
- Orden «Permisos de sitios» en la paleta: lista cada sitio con su permiso; elegir uno lo quita y el sitio vuelve a preguntar.
- Las ventanas privadas nunca consultan ni guardan permisos.
- Textos en inglés y español.

## No objetivos

- Ubicación: la vía pública de WebKit solo existe desde macOS 27 y este Mac va en 26.6, así que no se puede probar. Queda para cuando se pueda.
- Notificaciones web: WebKit no tiene vía pública.
- Sincronizar permisos entre Macs: cada Mac decide los suyos.

## Anti-objetivos

- Conceder la cámara o el micrófono a un sitio que no se ha aprobado, o a otro origen del mismo dominio.
- Que «Permitir esta vez» deje rastro.

## Enfoques

Solo hay uno sensato: WebKit ya llama a Nada en cada petición (`requestMediaCapturePermissionFor`), así que basta con consultar la lista guardada antes de mostrar el aviso. Claude lo propuso y Vicent lo aprobó.

## Cómo

- `NadaCore/SitePermissions.swift`: la lista y sus reglas, con tests. Una petición de cámara y micrófono a la vez se concede si ambos están permitidos, se deniega si alguno está denegado y se pregunta en otro caso; al responder, se guarda para los dos.
- Se guarda en `~/Library/Application Support/Nada/permissions.json`, con la misma protección que el historial: si el archivo no se puede leer, no se sobrescribe.
- La orden va en el menú Historial, junto a «Borrar cookies y datos de sitios».
