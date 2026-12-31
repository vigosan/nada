export const LANGS = ["en", "es"] as const;
export type Lang = (typeof LANGS)[number];

export const SITE_URL = "https://nada.vicent.io";
export const DOWNLOAD: string | null = "https://github.com/vigosan/nada/releases/latest/download/Nada.zip";
export const CONTACT = "hello@vicent.io";
export const REPO = "https://github.com/vigosan/nada";
export const UPDATED = "2026-12-31";
export const CONFIG_SAMPLE = `# ~/.config/nada/config
theme = light:TokyoNight Day,dark:TokyoNight
font-family = MonoLisa
unfocused-split-opacity = 0.7
keybind = ctrl+h=focus_left
keybind = ctrl+shift+v=split_right
keybind = cmd+w=unbind`;

const en = {
  lang: "en" as Lang,
  other: "es" as Lang,
  switchLabel: "Español",
  theme: { system: "Theme: system", light: "Theme: light", dark: "Theme: dark" },
  routes: { home: "/", privacy: "/privacy", support: "/support", stats: "/stats", changelog: "/changelog" },
  meta: {
    title: "Nada: a browser with nothing on it",
    description:
      "A keyboard-driven browser for Mac that shows the page and nothing else: no address bar, no buttons, no ads. Tabs, split panes and a command palette on ⌘K.",
  },
  demo: {
    hint: "Press [⌘K] or click the window to try it",
    placeholder: "URL, search, tab or command…",
    blank: "New tab",
    newTab: "New tab",
    close: "Close pane or tab",
    splitRight: "Split right",
    splitDown: "Split down",
    open: "Open",
    search: "Search",
  },
  home: {
    tagline: "A browser with nothing on it",
    intro:
      "Nada is a Mac browser that shows the page and nothing else. No address bar, no buttons, no ads. Everything happens from the keyboard, starting with [⌘K].",
    download: "Download for Mac",
    soon: "Download coming soon",
    requirements: "macOS 15.4 or later",
    downloads: { one: "download", other: "downloads" },
    unique: {
      title: "What other browsers don't do",
      lede: "Built in, with no extensions to install.",
      shot: "Nada with a YouTube video of Big Buck Bunny filling the whole window, with no page around it",
      items: [
        {
          title: "Video that fills the window",
          text: "[⇧⌘F] stretches the video on YouTube or any site to the whole window, controls and subtitles included, without switching to the Mac's full screen. [esc] puts it back.",
        },
        {
          title: "Video up to 4×",
          text: "[⌥⌘.] and [⌥⌘,] change the speed by quarters, from 0.25× to 4×, past YouTube's 2× limit. [⌥⌘P] floats the video above every window.",
        },
        {
          title: "Links without the mouse",
          text: "[f] puts a label on every link and button: type it to press it. [v] opens the link in a pane beside the page, so you read it without losing where you were.",
        },
        {
          title: "No cookie notices",
          text: "Nada hides the cookie notices that cover the page, and on YouTube it presses \"Reject all\" for you so it stops asking on every visit.",
        },
        {
          title: "Driven from the terminal",
          text: "Turn on remote-control in the config and the Nada executable opens pages, runs JavaScript and saves the text or a screenshot of the active tab from a script.",
        },
        {
          title: "Any page as Markdown",
          text: "nada markdown prints a tab with its headings, links, lists and code, ready to paste into your notes. If the page is an article, the menus and the ads stay out.",
        },
        {
          title: "Your agent reads your tabs",
          text: "Set remote-control = read and nada mcp lets Claude Code or any MCP agent list your tabs and read them, signed-in pages included. It cannot open, click or type, private windows stay out, and it is off until you turn it on.",
        },
        {
          title: "Set up like Ghostty",
          text: "Theme, font and every shortcut in one text file with Ghostty's syntax, and any Ghostty theme by its name.",
        },
      ],
    },
    sections: [
      {
        title: "One box for everything",
        text: "Press [⌘K] and type an address, a search, the name of an open tab or a command. That box is the whole interface. Searches go to DuckDuckGo, Google or Brave Search, whichever you pick in the settings.",
      },
      {
        title: "It remembers where you go",
        text: "As you type, the palette suggests the pages you visit most, with a site's home page first. [⌘B] saves the page in a category of bookmarks and [⌥⌘B] browses them. When you open Nada again, your tabs are where you left them.",
      },
      {
        title: "Split it like your terminal",
        text: "[⌘D] splits the tab to the right and [⇧⌘D] splits it down. Move between panes with [⌥⌘] and the arrow keys, resize them with [⌃⌘] and the arrows, and zoom one with [⇧⌘↩]. The panes without focus dim, so you always know where you are typing.",
        shot: "Nada with vicent.io and the Nada website open side by side in two panes",
      },
      {
        title: "Leave the mouse alone",
        text: "Press [f] and every link and button gets a label: type it to press it. [j] and [k] scroll, [d] and [u] move half a page, and [gg] and [G] jump to the top and the bottom, like in Vim.",
      },
      {
        title: "Ads never load",
        text: "Nada blocks ads and trackers before they download, with the EasyList and EasyPrivacy filter lists compiled by Brave's open-source engine. Turn it off from the settings when a site needs it.",
      },
      {
        title: "Your terminal's colours",
        text: "Nada has a light and a dark theme and follows the system. It also reads Ghostty theme files, so any theme you use in your terminal works here by its name.",
      },
      {
        title: "Developer tools included",
        text: "[⌥⌘I] opens the Web Inspector: elements, console, network and sources.",
      },
      {
        title: "A native Mac app",
        text: "Written in Swift on WebKit, the engine behind Safari. No Electron, and no browser inside a browser.",
      },
    ],
    shortcutsTitle: "Every shortcut",
    shortcuts: [
      {
        title: "Page",
        items: [
          { keys: ["⌘K"], text: "Open the palette" },
          { keys: ["⌘L"], text: "Edit the current address" },
          { keys: ["⌘R"], text: "Reload" },
          { keys: ["⌘←", "⌘→"], text: "Back and forward" },
          { keys: ["⌘F"], text: "Find in the page" },
          { keys: ["⌘G", "⇧⌘G"], text: "Next and previous match" },
          { keys: ["⌘B"], text: "Bookmark the page in a category" },
          { keys: ["⌥⌘B"], text: "Browse your bookmarks" },
          { keys: ["⌘+", "⌘-", "⌘0"], text: "Zoom in, zoom out, actual size" },
        ],
      },
      {
        title: "Tabs",
        items: [
          { keys: ["⌘T"], text: "New tab" },
          { keys: ["⌘W"], text: "Close the pane, the tab when it is the last one, and the window after the last tab" },
          { keys: ["⌘1 – ⌘9"], text: "Go to a tab by its number" },
          { keys: ["⌃⇥", "⌃⇧⇥", "⇧⌘]", "⇧⌘["], text: "Next and previous tab" },
          { keys: ["⇧⌘T"], text: "Reopen what you just closed" },
        ],
      },
      {
        title: "Panes",
        items: [
          { keys: ["⌘D"], text: "Split right" },
          { keys: ["⇧⌘D"], text: "Split down" },
          { keys: ["⌥⌘←", "⌥⌘→", "⌥⌘↑", "⌥⌘↓"], text: "Move to the pane on that side" },
          { keys: ["⌘[", "⌘]"], text: "Previous and next pane" },
          { keys: ["⌃⌘←", "⌃⌘→", "⌃⌘↑", "⌃⌘↓"], text: "Move the divider" },
          { keys: ["⌃⌘="], text: "Make the panes equal" },
          { keys: ["⇧⌘↩"], text: "Zoom the pane, or restore it" },
        ],
      },
      {
        title: "Without the mouse",
        items: [
          { keys: ["f"], text: "Label every link and button, then type a label to press it" },
          { keys: ["F"], text: "The same, opening the link in a new tab" },
          { keys: ["j", "k"], text: "Scroll down and up" },
          { keys: ["h", "l"], text: "Scroll left and right" },
          { keys: ["d", "u"], text: "Half a page down and up" },
          { keys: ["gg", "G"], text: "Top and bottom of the page" },
        ],
      },
      {
        title: "Window",
        items: [
          { keys: ["⌘↩"], text: "Full screen" },
          { keys: ["⌃⌘0"], text: "Cycle the window through ⅔, ¾ and full size, centred" },
          { keys: ["⌥⌘I"], text: "Developer tools" },
          { keys: ["⌘,"], text: "Settings" },
          { keys: ["⇧⌘,"], text: "Reload the configuration" },
        ],
      },
    ],
    configTitle: "One text file, like Ghostty",
    configText: "The theme, the font, the panes and every shortcut live in a plain text file with Ghostty's syntax. Save it and press [⇧⌘,] to apply it without restarting.",
    closingTitle: "Nothing to learn but [⌘K]",
  },
  privacy: {
    title: "Privacy policy",
    updated: `Last updated ${UPDATED}`,
    sections: [
      {
        heading: "The app",
        body: [
          "Nada does not collect, store or share any personal data. It has no accounts, analytics or telemetry.",
          "Like any browser, Nada connects to the sites you open and to the search engine you choose in the settings. Those sites receive what any browser sends them, such as your IP address.",
          "Your history, bookmarks, cookies and site data stay on your Mac, in the app's own storage, unless you turn on sync.",
          "Sync is off until you turn it on in the settings of each Mac. It then keeps a file per Mac in the Nada folder of your own iCloud Drive, readable by anyone who can open that folder, with your bookmarks, settings, themes, page zoom and the list of your extensions. Your history is only added if you also turn on Sync history. Cookies, passwords and site data are never synced. Turning sync off stops it but leaves those files, which you can delete from iCloud Drive.",
          "The ad and tracker filters are lists stored on your Mac. Once a day Nada downloads newer ones from GitHub, a request that carries your IP address and nothing about what you browse. Nada does not report what it blocks or which pages you visit.",
          "If you install extensions, Nada asks the Chrome Web Store once a day whether there are newer versions and downloads them from there. That request goes to Google with your IP address, the identifiers of those extensions and the version you have of each. Without extensions there is no request.",
          "To keep itself up to date, Nada checks nada.vicent.io/appcast.xml for a new version from time to time and, when there is one, downloads it from GitHub. Those requests carry the version of Nada you have and, like any request, your IP address, and nothing about what you browse. You can also check by hand from the Nada menu.",
        ],
      },
      {
        heading: "This website",
        body: [
          "This website is hosted on Vercel, which processes technical request data, such as your IP address, to deliver the pages.",
          "It uses no cookies and no analytics. It remembers whether you chose the light or dark page in your browser's local storage, which never leaves your device.",
          `For any question about privacy, write to ${CONTACT}.`,
        ],
      },
    ],
  },
  support: {
    title: "Support",
    email: "Email support",
    body: [
      `For help, bug reports or ideas, write to ${CONTACT}. Please include your macOS version and, if a page misbehaves, its address.`,
      "Every keyboard shortcut is listed on the home page and can be changed in ~/.config/nada/config, along with the theme and the font.",
    ],
  },
  stats: {
    title: "How many times Nada is downloaded",
    lede: "Nada has no telemetry, so it doesn't know who uses it. What is public is how many times Nada.zip is downloaded from GitHub, and a first install and each automatic update download that same file. These figures come from that.",
    total: "Downloads of Nada.zip, updates included",
    versionsTitle: "Versions",
    versionsText: "How many times each version was downloaded, newest first.",
    versionsDownloads: "Downloads",
    howTitle: "How it's counted",
    how: [
      "Every download of Nada.zip from GitHub counts: the one from this page and the one the app makes when it updates itself, since both fetch the same file. So these are downloads, not people.",
      "Bots that fetch every file are counted too, because there is no file only they ask for.",
      "The total includes test (pre-release) versions and older versions; the table lists only the latest stable ones.",
    ],
    error: "The figures could not be loaded. Try reloading the page.",
  },
  changelog: { title: "What's new" },
  footer: { changelog: "What's new", privacy: "Privacy", support: "Support", stats: "Stats", github: "GitHub", by: "Made by" },
};

export type Content = typeof en;

const es: Content = {
  lang: "es",
  other: "en",
  switchLabel: "English",
  theme: { system: "Tema: sistema", light: "Tema: claro", dark: "Tema: oscuro" },
  routes: { home: "/es", privacy: "/es/privacidad", support: "/es/soporte", stats: "/es/estadisticas", changelog: "/es/novedades" },
  meta: {
    title: "Nada: un navegador sin nada",
    description:
      "Un navegador para Mac manejado con el teclado que enseña la página y nada más: sin barra de direcciones, sin botones, sin anuncios. Pestañas, paneles y una paleta de órdenes en ⌘K.",
  },
  demo: {
    hint: "Pulsa [⌘K] o haz clic en la ventana para probarlo",
    placeholder: "URL, búsqueda, pestaña u orden…",
    blank: "Pestaña nueva",
    newTab: "Pestaña nueva",
    close: "Cerrar panel o pestaña",
    splitRight: "Dividir a la derecha",
    splitDown: "Dividir abajo",
    open: "Abrir",
    search: "Buscar",
  },
  home: {
    tagline: "Un navegador sin nada",
    intro:
      "Nada es un navegador para Mac que enseña la página y nada más. Sin barra de direcciones, sin botones, sin anuncios. Todo se hace con el teclado, empezando por [⌘K].",
    download: "Descargar para Mac",
    soon: "Descarga disponible pronto",
    requirements: "macOS 15.4 o posterior",
    downloads: { one: "descarga", other: "descargas" },
    unique: {
      title: "Lo que no hacen otros navegadores",
      lede: "De serie, sin instalar extensiones.",
      shot: "Nada con un vídeo de Big Buck Bunny en YouTube ocupando toda la ventana, sin la página alrededor",
      items: [
        {
          title: "Vídeo a toda la ventana",
          text: "[⇧⌘F] estira el vídeo de YouTube o de cualquier web a toda la ventana, con sus controles y subtítulos, sin pasar a la pantalla completa del Mac. [esc] lo devuelve a su sitio.",
        },
        {
          title: "Vídeo hasta 4×",
          text: "[⌥⌘.] y [⌥⌘,] cambian la velocidad de cuarto en cuarto, de 0,25× a 4×, pasando el tope de 2× de YouTube. [⌥⌘P] saca el vídeo a flotar encima de todas las ventanas.",
        },
        {
          title: "Enlaces sin ratón",
          text: "[f] pone una etiqueta a cada enlace y botón: escríbela para pulsarlo. [v] abre el enlace en un panel al lado, para leerlo sin perder la página de la que vienes.",
        },
        {
          title: "Sin avisos de cookies",
          text: "Nada oculta los avisos de cookies que tapan la página y, en YouTube, pulsa «Rechazar todo» por ti para que no vuelva a preguntar en cada visita.",
        },
        {
          title: "Se maneja desde la terminal",
          text: "Activa remote-control en la configuración y el propio ejecutable de Nada abre páginas, ejecuta JavaScript y guarda el texto o una captura de la pestaña activa desde un script.",
        },
        {
          title: "Cualquier página en Markdown",
          text: "nada markdown saca una pestaña con sus títulos, enlaces, listas y código, para pegarla en tus notas. Si la página es un artículo, los menús y los anuncios se quedan fuera.",
        },
        {
          title: "Tu agente lee tus pestañas",
          text: "Pon remote-control = read y nada mcp deja que Claude Code o cualquier agente con MCP liste tus pestañas y las lea, también las que tienen tu sesión iniciada. No puede abrir, pulsar ni escribir, las ventanas privadas quedan fuera y viene apagado hasta que tú lo enciendas.",
        },
        {
          title: "Se configura como Ghostty",
          text: "El tema, la fuente y cada atajo en un archivo de texto con la sintaxis de Ghostty, y cualquier tema de Ghostty por su nombre.",
        },
      ],
    },
    sections: [
      {
        title: "Una caja para todo",
        text: "Pulsa [⌘K] y escribe una dirección, una búsqueda, el nombre de una pestaña abierta o una orden. Esa caja es toda la interfaz. Las búsquedas van a DuckDuckGo, Google o Brave Search, el que elijas en los ajustes.",
      },
      {
        title: "Recuerda por dónde vas",
        text: "Mientras escribes, la paleta sugiere las páginas que más visitas, con la portada de cada web primero. [⌘B] guarda la página en una categoría de marcadores y [⌥⌘B] los recorre. Al abrir Nada de nuevo, tus pestañas están donde las dejaste.",
      },
      {
        title: "Divídelo como tu terminal",
        text: "[⌘D] divide la pestaña a la derecha y [⇧⌘D] la divide hacia abajo. Muévete entre paneles con [⌥⌘] y las flechas, cambia su tamaño con [⌃⌘] y las flechas, y amplía uno con [⇧⌘↩]. Los paneles sin foco se oscurecen, para que siempre sepas dónde escribes.",
        shot: "Nada con vicent.io y la web de Nada abiertas una al lado de la otra en dos paneles",
      },
      {
        title: "Deja el ratón quieto",
        text: "Pulsa [f] y cada enlace y botón recibe una etiqueta: escríbela para pulsarlo. [j] y [k] desplazan la página, [d] y [u] mueven media página, y [gg] y [G] saltan al principio y al final, como en Vim.",
      },
      {
        title: "Los anuncios no llegan a cargar",
        text: "Nada bloquea anuncios y rastreadores antes de que se descarguen, con las listas EasyList y EasyPrivacy compiladas por el motor de código abierto de Brave. Desactívalo desde los ajustes cuando una web lo necesite.",
      },
      {
        title: "Los colores de tu terminal",
        text: "Nada tiene un tema claro y uno oscuro y sigue al sistema. También lee los archivos de tema de Ghostty, así que cualquier tema que uses en tu terminal funciona aquí por su nombre.",
      },
      {
        title: "Con herramientas de desarrollador",
        text: "[⌥⌘I] abre el inspector web: elementos, consola, red y fuentes.",
      },
      {
        title: "Una app nativa de Mac",
        text: "Escrita en Swift sobre WebKit, el motor de Safari. Sin Electron y sin un navegador dentro de otro.",
      },
    ],
    shortcutsTitle: "Todos los atajos",
    shortcuts: [
      {
        title: "Página",
        items: [
          { keys: ["⌘K"], text: "Abrir la paleta" },
          { keys: ["⌘L"], text: "Editar la dirección actual" },
          { keys: ["⌘R"], text: "Recargar" },
          { keys: ["⌘←", "⌘→"], text: "Atrás y adelante" },
          { keys: ["⌘F"], text: "Buscar en la página" },
          { keys: ["⌘G", "⇧⌘G"], text: "Coincidencia siguiente y anterior" },
          { keys: ["⌘B"], text: "Guardar la página en una categoría de marcadores" },
          { keys: ["⌥⌘B"], text: "Explorar tus marcadores" },
          { keys: ["⌘+", "⌘-", "⌘0"], text: "Acercar, alejar y tamaño real" },
        ],
      },
      {
        title: "Pestañas",
        items: [
          { keys: ["⌘T"], text: "Pestaña nueva" },
          { keys: ["⌘W"], text: "Cerrar el panel, la pestaña si es el último y la ventana tras la última pestaña" },
          { keys: ["⌘1 – ⌘9"], text: "Ir a una pestaña por su número" },
          { keys: ["⌃⇥", "⌃⇧⇥", "⇧⌘]", "⇧⌘["], text: "Pestaña siguiente y anterior" },
          { keys: ["⇧⌘T"], text: "Reabrir lo que acabas de cerrar" },
        ],
      },
      {
        title: "Paneles",
        items: [
          { keys: ["⌘D"], text: "Dividir a la derecha" },
          { keys: ["⇧⌘D"], text: "Dividir abajo" },
          { keys: ["⌥⌘←", "⌥⌘→", "⌥⌘↑", "⌥⌘↓"], text: "Ir al panel de ese lado" },
          { keys: ["⌘[", "⌘]"], text: "Panel anterior y siguiente" },
          { keys: ["⌃⌘←", "⌃⌘→", "⌃⌘↑", "⌃⌘↓"], text: "Mover el divisor" },
          { keys: ["⌃⌘="], text: "Igualar los paneles" },
          { keys: ["⇧⌘↩"], text: "Ampliar el panel o restaurarlo" },
        ],
      },
      {
        title: "Sin ratón",
        items: [
          { keys: ["f"], text: "Etiquetar cada enlace y botón, y escribir una etiqueta para pulsarlo" },
          { keys: ["F"], text: "Lo mismo, abriendo el enlace en una pestaña nueva" },
          { keys: ["j", "k"], text: "Bajar y subir" },
          { keys: ["h", "l"], text: "Mover a izquierda y derecha" },
          { keys: ["d", "u"], text: "Media página abajo y arriba" },
          { keys: ["gg", "G"], text: "Principio y final de la página" },
        ],
      },
      {
        title: "Ventana",
        items: [
          { keys: ["⌘↩"], text: "Pantalla completa" },
          { keys: ["⌃⌘0"], text: "Pasar la ventana por ⅔, ¾ y tamaño completo, centrada" },
          { keys: ["⌥⌘I"], text: "Herramientas de desarrollador" },
          { keys: ["⌘,"], text: "Ajustes" },
          { keys: ["⇧⌘,"], text: "Recargar la configuración" },
        ],
      },
    ],
    configTitle: "Un archivo de texto, como Ghostty",
    configText: "El tema, la fuente, los paneles y cada atajo viven en un archivo de texto con la sintaxis de Ghostty. Guárdalo y pulsa [⇧⌘,] para aplicarlo sin reiniciar.",
    closingTitle: "Nada que aprender salvo [⌘K]",
  },
  privacy: {
    title: "Política de privacidad",
    updated: `Última actualización: ${UPDATED}`,
    sections: [
      {
        heading: "La app",
        body: [
          "Nada no recoge, guarda ni comparte ningún dato personal. No tiene cuentas, analítica ni telemetría.",
          "Como cualquier navegador, Nada se conecta a las webs que abres y al buscador que eliges en los ajustes. Esas webs reciben lo que les envía cualquier navegador, como tu dirección IP.",
          "Tu historial, tus marcadores, tus cookies y los datos de las webs se quedan en tu Mac, en el almacenamiento propio de la app, salvo que actives la sincronización.",
          "La sincronización está apagada hasta que la activas en los ajustes de cada Mac. Entonces guarda un archivo por Mac en la carpeta Nada de tu propio iCloud Drive, legible por quien pueda abrir esa carpeta, con tus marcadores, ajustes, temas, el zoom de las páginas y la lista de tus extensiones. El historial solo se añade si activas también Sincronizar historial. Las cookies, las contraseñas y los datos de las webs nunca se sincronizan. Al apagarla se detiene, pero esos archivos se quedan y puedes borrarlos desde iCloud Drive.",
          "Los filtros de anuncios y rastreadores son listas guardadas en tu Mac. Una vez al día Nada descarga de GitHub otras más nuevas, con una petición que lleva tu dirección IP y nada sobre lo que navegas. Nada no informa de lo que bloquea ni de las páginas que visitas.",
          "Si instalas extensiones, Nada pregunta una vez al día a la Chrome Web Store si hay versiones nuevas y las descarga de allí. Esa petición va a Google con tu dirección IP, el identificador de esas extensiones y la versión que tienes de cada una. Sin extensiones no hay petición.",
          "Para mantenerse al día, Nada consulta de vez en cuando nada.vicent.io/appcast.xml por si hay una versión nueva y, cuando la hay, la descarga de GitHub. Esas peticiones llevan la versión de Nada que tienes y, como cualquier petición, tu dirección IP, y nada sobre lo que navegas. También puedes buscar actualizaciones a mano desde el menú Nada.",
        ],
      },
      {
        heading: "Esta web",
        body: [
          "Esta web está alojada en Vercel, que procesa datos técnicos de las peticiones, como tu dirección IP, para servir las páginas.",
          "No usa cookies ni analítica. Recuerda si elegiste la página clara u oscura en el almacenamiento local de tu navegador, que nunca sale de tu dispositivo.",
          `Para cualquier duda sobre privacidad, escribe a ${CONTACT}.`,
        ],
      },
    ],
  },
  support: {
    title: "Soporte",
    email: "Escribir a soporte",
    body: [
      `Para pedir ayuda, avisar de un fallo o proponer ideas, escribe a ${CONTACT}. Incluye tu versión de macOS y, si una página falla, su dirección.`,
      "Todos los atajos de teclado están en la página de inicio y se pueden cambiar en ~/.config/nada/config, igual que el tema y la fuente.",
    ],
  },
  stats: {
    title: "Cuántas veces se descarga Nada",
    lede: "Nada no tiene telemetría, así que no sabe quién lo usa. Lo que sí es público es cuántas veces se descarga Nada.zip de GitHub, y tanto la primera instalación como cada actualización automática bajan ese mismo fichero. Con eso salen estas cifras.",
    total: "Descargas de Nada.zip, actualizaciones incluidas",
    versionsTitle: "Versiones",
    versionsText: "Cuántas veces se descargó cada versión, de la más nueva a la más antigua.",
    versionsDownloads: "Descargas",
    howTitle: "Cómo se cuenta",
    how: [
      "Cuenta cada descarga de Nada.zip desde GitHub: la de esta página y la que hace la app cuando se actualiza sola, porque las dos bajan el mismo fichero. Así que son descargas, no personas.",
      "También cuentan los programas automáticos que se bajan todos los ficheros, porque no hay ningún fichero que solo pidan ellos.",
      "El total incluye las versiones de prueba (preliminares) y las versiones antiguas; la tabla solo muestra las últimas versiones estables.",
    ],
    error: "No se han podido cargar las cifras. Prueba a recargar la página.",
  },
  changelog: { title: "Novedades" },
  footer: { changelog: "Novedades", privacy: "Privacidad", support: "Soporte", stats: "Estadísticas", github: "GitHub", by: "Hecho por" },
};

export const content: Record<Lang, Content> = { en, es };
