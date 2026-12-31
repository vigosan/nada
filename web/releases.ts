import { content, type Lang, LANGS } from "./content.ts";

export type Release = { version: string; date: string; notes: Record<Lang, string[]> };

export const RELEASES: Release[] = [
  {
    version: "0.2.1",
    date: "2026-12-31",
    notes: {
      en: [
        "Closing a tab with unsaved changes could skip the question when the page was busy, and what you had written was lost. Now Nada waits for the page to answer, and if it takes longer than a second it asks you itself.",
        "Nada also asks when you close a whole window or quit: a single question per window, with the sites where you would lose changes.",
      ],
      es: [
        "Al cerrar una pestaña con cambios sin guardar, Nada podía saltarse la pregunta si la página estaba ocupada, y se perdía lo escrito. Ahora espera a que la página conteste y, si tarda más de un segundo, pregunta ella.",
        "Nada pregunta también al cerrar la ventana entera o al salir: una sola pregunta por ventana, con los sitios donde perderías cambios.",
      ],
    },
  },
  {
    version: "0.2.0",
    date: "2026-12-31",
    notes: {
      en: [
        "This version fixes several security problems, so update as soon as you can. A website can no longer open tabs without a click, press the Vim shortcuts for you or reuse on another port a certificate you accepted. iCloud sync now starts turned off: if you were using it, turn it back on in the settings of each Mac. History is shared only if you ask for it separately.",
        "An unexpected quit no longer loses your tabs. Nada asks before closing a tab with unsaved changes and before clearing the history. Tabs you have not used for six hours stop taking up memory and come back when you pick them; change that with `suspend-tabs-after` in the config. A page's dialogs stay in its own tab.",
        "⌘K searches better, answers at once even with a full history, and works with the mouse. It can also turn off the Vim shortcuts or the ad blocking on a single site. Email links open your mail app. Dividers can be dragged. Titles stay readable with many tabs open. Extensions update themselves.",
        "From the terminal, `nada markdown` prints a tab as Markdown, and `nada mcp` lets an agent list and read your tabs. With `remote-control = read` other programs can read, but not open or run anything; it stays off until you turn it on.",
      ],
      es: [
        "Esta versión corrige varios fallos de seguridad: actualiza cuanto antes. Una web ya no puede abrir pestañas sin que hagas clic, pulsar los atajos Vim por ti ni reutilizar un certificado que aceptaste para otro puerto. La sincronización con iCloud viene apagada: si la usabas, vuelve a activarla en los ajustes de cada Mac. El historial se comparte solo si lo pides aparte.",
        "Un cierre inesperado ya no pierde las pestañas. Nada pregunta antes de cerrar una pestaña con cambios sin guardar y antes de borrar el historial. Las pestañas que llevan seis horas sin usarse dejan de ocupar memoria y vuelven al elegirlas; se cambia con `suspend-tabs-after` en la configuración. Los avisos de una página se quedan en su pestaña.",
        "⌘K busca mejor, responde al instante con el historial lleno y admite el ratón. Desde ahí también se apagan los atajos Vim o el bloqueo de anuncios en un solo sitio. Los enlaces de correo abren tu app de correo. Los divisores se arrastran. Con muchas pestañas se siguen leyendo los títulos. Las extensiones se actualizan solas.",
        "Desde la terminal, `nada markdown` saca una pestaña como Markdown, y `nada mcp` deja que un agente liste y lea tus pestañas. Con `remote-control = read` otros programas pueden leer, pero no abrir ni ejecutar nada; sigue apagado hasta que lo enciendas.",
      ],
    },
  },
  {
    version: "0.1.8",
    date: "2026-12-06",
    notes: {
      en: [
        "The ad blocking lists renew themselves every day. YouTube no longer shows ads in the sidebar, on the home page or in searches. Turning off ad blocking also turns off the fixes for YouTube and for cookie notices.",
      ],
      es: [
        "Las listas de bloqueo de anuncios se renuevan solas cada día. YouTube ya no muestra anuncios en la barra lateral, en la portada ni en las búsquedas. Al apagar el bloqueo de anuncios también se apagan los arreglos para YouTube y los avisos de cookies.",
      ],
    },
  },
  {
    version: "0.1.7",
    date: "2026-12-06",
    notes: {
      en: [
        "Nada speaks English and Spanish and follows the system's language. The first time you open it, a guide teaches you the shortcuts by pressing the real keys. Reader mode with ⌥⌘R, from ⌘K or from the View menu. Camera and microphone are asked for once per site, can be allowed just this once, and ⌘K shows and forgets what you have allowed. Import bookmarks and history from Chrome, Brave, Arc, Edge and Safari from ⌘K. YouTube videos no longer come with ads.",
      ],
      es: [
        "Nada habla español e inglés y sigue el idioma del sistema. La primera vez que lo abres, una guía te enseña los atajos pulsando las teclas de verdad. Modo lectura con ⌥⌘R, desde ⌘K o desde el menú Ver. La cámara y el micrófono se piden una vez por web, se pueden permitir solo esta vez, y desde ⌘K ves y olvidas lo que has permitido. Importa marcadores e historial de Chrome, Brave, Arc, Edge y Safari desde ⌘K. Los vídeos de YouTube ya no traen anuncios.",
      ],
    },
  },
  {
    version: "0.1.6",
    date: "2026-12-01",
    notes: {
      en: [
        "Sync your bookmarks, history, extensions, settings and config between your Macs through iCloud Drive. Bookmark categories can be renamed. A new command opens the config file from ⌘K and from the Nada menu.",
      ],
      es: [
        "Sincroniza tus marcadores, historial, extensiones, ajustes y configuración entre tus Macs a través de iCloud Drive. Las categorías de marcadores se pueden renombrar. Nueva orden para abrir el archivo de configuración desde ⌘K y desde el menú Nada.",
      ],
    },
  },
  {
    version: "0.1.5",
    date: "2026-11-30",
    notes: {
      en: [
        "The \"Add to Chrome\" button in the Chrome Web Store installs the extension in Nada. The body of Gmail messages shows again: ad blocking no longer hides on every site what the lists hid only on some.",
      ],
      es: [
        "El botón «Añadir a Chrome» de la Chrome Web Store instala la extensión en Nada. El cuerpo de los correos de Gmail vuelve a verse: el bloqueo de anuncios ya no oculta en todas las webs lo que las listas solo ocultaban en algunas.",
      ],
    },
  },
  {
    version: "0.1.4",
    date: "2026-11-30",
    notes: {
      en: [
        "The \"Sign in\" button on 1Password's welcome page now opens its sign-in page: extension pages that lead to a website open in a normal tab.",
      ],
      es: [
        "El botón «Sign in» de la bienvenida de 1Password ya abre su página de inicio de sesión: las páginas de una extensión que llevan a una web se abren en una pestaña normal.",
      ],
    },
  },
  {
    version: "0.1.3",
    date: "2026-11-30",
    notes: {
      en: [
        "Video that fills the window with ⇧⌘F, floating video with ⌥⌘P, video speed up to 4× (⌥⌘. and ⌥⌘,) and links that open in a pane beside the page with v. YouTube no longer asks about cookies on every visit.",
      ],
      es: [
        "Vídeo a toda la ventana con ⇧⌘F, vídeo flotante con ⌥⌘P, velocidad del vídeo hasta 4× (⌥⌘. y ⌥⌘,), abrir un enlace en un panel al lado con v, y YouTube ya no pregunta por las cookies en cada visita.",
      ],
    },
  },
  {
    version: "0.1.2",
    date: "2026-11-23",
    notes: {
      en: [
        "Web extensions (1Password, Bitwarden… from the Chrome Web Store), downloads, private windows, session restore with panes and history, zoom per site, hidden cookie notices, more blocking lists, control from the terminal, copying the address with ⇧⌘C and link labels without the letter f.",
      ],
      es: [
        "Extensiones web (1Password, Bitwarden… desde la Chrome Web Store), descargas, ventanas privadas, restauración de sesión con paneles e historial, zoom por sitio, avisos de cookies ocultos, más listas de bloqueo, control desde el terminal, copiar dirección con ⇧⌘C y etiquetas de enlaces sin la letra f.",
      ],
    },
  },
  {
    version: "0.1.1",
    date: "2026-11-18",
    notes: {
      en: ["The first version notarized by Apple. It opens normally and updates itself."],
      es: ["Primera versión notarizada por Apple. Se abre con normalidad y se actualiza sola."],
    },
  },
  {
    version: "0.1.0",
    date: "2026-11-18",
    notes: {
      en: [
        "The first test version. Signed with Developer ID but not yet notarized by Apple: the first time you open it, allow it in System Settings › Privacy & Security › Open Anyway.",
      ],
      es: [
        "Primera versión de prueba. Firmada con Developer ID pero todavía sin notarizar por Apple: al abrirla por primera vez hay que permitirla en Ajustes del Sistema › Privacidad y seguridad › Abrir igualmente.",
      ],
    },
  },
];

function release(version: string): Release {
  const found = RELEASES.find((candidate) => candidate.version === version);
  if (!found) throw new Error(`No notes for Nada ${version}: write them in web/releases.ts`);
  return found;
}

export function markdownFor(version: string): string {
  return [...release(version).notes.es, `Requiere ${content.es.home.requirements}.`].join("\n\n");
}

const html = (text: string) =>
  text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replace(/`([^`]+)`/g, "<code>$1</code>");

export function withNotes(feed: string): string {
  return feed.replace(/<item>[^]*?<\/item>/g, (item) => {
    const version = item.match(/<sparkle:shortVersionString>([^<]+)</)?.[1] ?? "";
    const { notes } = release(version);
    const descriptions = LANGS.map(
      (lang) => `            <description xml:lang="${lang}"><![CDATA[${notes[lang].map((text) => `<p>${html(text)}</p>`).join("")}]]></description>\n`,
    ).join("");
    return item.replace(/ *<description[^]*?<\/description>\n?/g, "").replace(/<\/title>\n/, (title) => title + descriptions);
  });
}
