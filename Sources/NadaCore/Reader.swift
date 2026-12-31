import Foundation

public enum Reader {
    public static let minimumText = 300

    public static func toggle(background: String, foreground: String, accent: String, fontFamily: String?, notice: String) -> String {
        let font = fontFamily.map { "\"\($0.replacingOccurrences(of: "\"", with: ""))\", system-ui, -apple-system, sans-serif" }
            ?? "system-ui, -apple-system, sans-serif"
        let look = ["background": background, "foreground": foreground, "accent": accent, "font": font, "notice": notice]
        let json = (try? JSONSerialization.data(withJSONObject: look, options: [.sortedKeys])).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        return """
        (() => {
          const look = \(json);
          if (document.getElementById("nada-reader")) {
            window.__nadaReaderClose?.();
            return "off";
          }
        \(ReadabilityScript.source)
          let article = null;
          try { article = new Readability(document.cloneNode(true)).parse(); } catch (error) {}
          if (!article || (article.textContent || "").trim().length < \(minimumText)) {
            document.getElementById("nada-reader-notice")?.remove();
            const host = document.createElement("div");
            host.id = "nada-reader-notice";
            host.style.cssText = "position:fixed;left:50%;bottom:2rem;transform:translateX(-50%);z-index:2147483646";
            const box = document.createElement("div");
            box.style.cssText = `padding:.6rem 1rem;border-radius:.6rem;background:${look.foreground};color:${look.background};font:14px/1.4 ${look.font}`;
            box.textContent = look.notice;
            host.attachShadow({ mode: "open" }).append(box);
            document.documentElement.append(host);
            setTimeout(() => host.remove(), 2500);
            return "none";
          }

          const parsed = new DOMParser().parseFromString(article.content, "text/html");
          parsed.querySelectorAll("script, style, link, meta, base, noscript, iframe, frame, frameset, object, embed, applet, form, input, button, select, textarea").forEach((el) => el.remove());
          parsed.querySelectorAll("*").forEach((el) => {
            for (const attribute of [...el.attributes]) {
              const name = attribute.name.toLowerCase();
              const scripted = /^(href|src|action|formaction|xlink:href)$/.test(name) && /^\\s*javascript:/i.test(attribute.value);
              if (name.startsWith("on") || name === "style" || name === "srcdoc" || scripted) el.removeAttribute(attribute.name);
            }
          });

          const host = document.createElement("div");
          host.id = "nada-reader";
          host.style.cssText = "position:fixed;inset:0;z-index:2147483647;overflow:auto";
          const root = host.attachShadow({ mode: "open" });
          const sheet = new CSSStyleSheet();
          sheet.replaceSync(`
            :host { display: block; background: ${look.background}; color: ${look.foreground}; color-scheme: light dark; }
            article { max-width: 38em; margin: 0 auto; padding: 4em 1.5em 6em; font: 19px/1.65 ${look.font}; overflow-wrap: break-word; }
            h1 { font-size: 2em; line-height: 1.2; letter-spacing: -0.01em; margin: 0 0 .4em; }
            h2, h3, h4 { line-height: 1.3; margin: 1.6em 0 .5em; }
            .byline { margin: 0 0 2.5em; opacity: .65; font-size: .9em; }
            a { color: ${look.accent}; }
            img, video, svg, figure { max-width: 100%; height: auto; }
            figure { margin: 1.5em 0; }
            figcaption { font-size: .85em; opacity: .7; }
            pre { overflow: auto; padding: 1em; border-radius: .4em; font-size: .85em; background: color-mix(in srgb, ${look.foreground} 8%, ${look.background}); }
            code { font-family: ui-monospace, Menlo, monospace; }
            blockquote { margin: 1.5em 0; padding-left: 1em; border-left: 3px solid color-mix(in srgb, ${look.foreground} 25%, ${look.background}); }
            table { border-collapse: collapse; } th, td { padding: .3em .6em; }
          `);
          root.adoptedStyleSheets = [sheet];
          const body = document.createElement("article");
          const title = document.createElement("h1");
          title.textContent = article.title || document.title;
          body.append(title);
          if (article.byline) {
            const byline = document.createElement("p");
            byline.className = "byline";
            byline.textContent = article.byline;
            body.append(byline);
          }
          body.append(...[...document.importNode(parsed.body, true).childNodes]);
          root.append(body);

          const saved = { overflow: document.documentElement.style.overflow, inert: document.body.inert, focus: document.activeElement, x: scrollX, y: scrollY };
          const onKey = (event) => {
            if (event.key !== "Escape" || event.metaKey || event.ctrlKey || event.altKey) return;
            event.preventDefault();
            event.stopImmediatePropagation();
            window.__nadaReaderClose();
          };
          window.__nadaReaderClose = () => {
            host.remove();
            document.removeEventListener("keydown", onKey, true);
            document.documentElement.style.overflow = saved.overflow;
            document.body.inert = saved.inert;
            saved.focus?.focus?.({ preventScroll: true });
            scrollTo(saved.x, saved.y);
            delete window.__nadaReaderClose;
          };
          document.addEventListener("keydown", onKey, true);
          document.documentElement.style.overflow = "hidden";
          document.documentElement.append(host);
          document.body.inert = true;
          host.tabIndex = -1;
          host.style.outline = "none";
          host.focus({ preventScroll: true });
          return "on";
        })()
        """
    }
}
