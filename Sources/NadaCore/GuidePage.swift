import Foundation

public enum GuidePage {
    public static let message = "nadaGuide"

    public static func html(keys: [GuideKey], language: Language, background: String, foreground: String, accent: String, importFrom: String?) -> String {
        let palette = keys.first { $0.step == .palette }?.keys ?? ""
        let hint = importFrom.map { Strings.comingFrom($0, palette: palette)[language] }
        let sections = keys.map { section($0, keys: keys, language: language, hint: hint) }.joined(separator: "\n")
        let dots = keys.map { "<b data-step=\"\(name($0.step))\"></b>" }.joined()
        return """
        <!doctype html>
        <html lang="\(language.rawValue)">
        <meta charset="utf-8">
        <title>\(escape(Strings.guide[language]))</title>
        <style>
          :root { --bg: \(background); --fg: \(foreground); --accent: \(accent); }
          html { color-scheme: light dark; }
          body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: var(--bg); color: var(--fg);
                 font: 15px/1.5 system-ui, -apple-system, sans-serif; -webkit-user-select: none; cursor: default; }
          main { width: min(30rem, 100% - 3rem); text-align: center; }
          section[hidden] { display: none; }
          section.enter { animation: enter 220ms cubic-bezier(.2, .8, .2, 1); }
          .keys { display: flex; justify-content: center; gap: .5rem; margin-bottom: 1.75rem; }
          kbd { min-width: 3.25rem; padding: .7rem .9rem; border-radius: .75rem; box-sizing: border-box;
                background: color-mix(in srgb, var(--fg) 7%, var(--bg)); border: 1px solid color-mix(in srgb, var(--fg) 18%, var(--bg));
                border-bottom-width: 4px; font: 600 1.9rem/1 system-ui, -apple-system, sans-serif; color: var(--fg);
                transition: transform 90ms ease-out, border-bottom-width 90ms ease-out, color 90ms ease-out; }
          .pressed kbd { transform: translateY(3px); border-bottom-width: 1px; color: var(--accent); }
          h1 { margin: 0; font-size: 1.15rem; font-weight: 600; letter-spacing: -.01em; }
          p { margin: .35rem 0 0; color: color-mix(in srgb, var(--fg) 62%, var(--bg)); }
          [data-hints="after"] { display: none; }
          .hints [data-hints="before"] { display: none; }
          .hints [data-hints="after"] { display: block; }
          .dots { display: flex; gap: .4rem; justify-content: center; margin-top: 2rem; }
          .dots b { width: .4rem; height: .4rem; border-radius: 50%; background: color-mix(in srgb, var(--fg) 20%, var(--bg)); }
          .dots b.on { background: var(--accent); }
          ol { list-style: none; margin: 0 0 1.25rem; padding: 0; text-align: left; }
          li { display: flex; justify-content: space-between; gap: 1rem; padding: .5rem .9rem; border-radius: .5rem;
               color: color-mix(in srgb, var(--fg) 62%, var(--bg)); }
          li.now { background: color-mix(in srgb, var(--fg) 7%, var(--bg)); color: var(--fg); }
          li.now span:last-child { color: var(--accent); }
          footer { position: fixed; bottom: 1rem; left: 0; right: 0; text-align: center; font-size: .75rem;
                   color: color-mix(in srgb, var(--fg) 40%, var(--bg)); }
          footer [data-focus="away"] { display: none; }
          .away footer [data-focus="here"] { display: none; }
          .away footer [data-focus="away"] { display: inline; }
          @keyframes enter { from { opacity: 0; transform: translateY(6px); } }
          @media (prefers-reduced-motion: reduce) {
            section.enter { animation: fade 160ms linear; }
            kbd { transition: color 90ms linear; }
            .pressed kbd { transform: none; border-bottom-width: 4px; }
            @keyframes fade { from { opacity: 0; } }
          }
        </style>
        <main>
        \(sections)
        <div class="dots">\(dots)</div>
        </main>
        <footer><span data-focus="here">\(escape(Strings.escToSkip[language]))</span><span data-focus="away">\(escape(palette)) › \(escape(Strings.skipGuide[language]))</span></footer>
        <script>
          (() => {
            const steps = [...document.querySelectorAll("section")];
            const dots = [...document.querySelectorAll(".dots b")];
            const show = (name, animate) => {
              const index = Math.max(0, steps.findIndex((s) => s.dataset.step === name));
              steps.forEach((s, i) => {
                s.hidden = i !== index;
                s.classList.remove("pressed");
                s.classList.toggle("enter", animate && i === index);
              });
              dots.forEach((d, i) => d.classList.toggle("on", i <= index));
            };
            let current = steps[0]?.dataset.step;
            show(current, false);
            window.nadaGuide = {
              show(name, hintsShown, guideFocused) {
                document.body.classList.toggle("hints", hintsShown);
                document.body.classList.toggle("away", !guideFocused);
                if (name === current) return;
                const leaving = steps.find((s) => s.dataset.step === current);
                current = name;
                const quick = matchMedia("(prefers-reduced-motion: reduce)").matches;
                leaving?.classList.add("pressed");
                setTimeout(() => show(name, document.visibilityState === "visible"), quick ? 0 : 160);
              },
            };
            addEventListener("keydown", (event) => {
              if (event.key !== "Escape") return;
              window.webkit?.messageHandlers.\(message)?.postMessage("skip");
            });
          })();
        </script>
        """
    }

    public static func show(_ step: GuideStep, hintsShown: Bool, guideFocused: Bool) -> String {
        "window.nadaGuide.show(\"\(name(step))\", \(hintsShown), \(guideFocused))"
    }

    private static func section(_ key: GuideKey, keys: [GuideKey], language: Language, hint: String?) -> String {
        guard key.step != .close else { return summary(keys, language: language, hint: hint) }
        let hints = key.step == .hint
            ? "<p data-hints=\"before\">\(escape(Strings.guideDetail(.hint)[language]))</p><p data-hints=\"after\">\(escape(Strings.hintsShownLine[language]))</p>"
            : "<p>\(escape(Strings.guideDetail(key.step)[language]))</p>"
        return """
        <section data-step="\(name(key.step))" hidden>
        <div class="keys">\(kbd(key.keys))</div>
        <h1>\(escape(Strings.guideTitle(key.step)[language]))</h1>
        \(hints)
        </section>
        """
    }

    private static func summary(_ keys: [GuideKey], language: Language, hint: String?) -> String {
        let rows = keys.map { key in
            let done = key.step != .close
            return "<li class=\"\(done ? "done" : "now")\"><span>\(done ? "✓ " : "")\(escape(Strings.guideSummary(key.step)[language]))</span><span>\(escape(key.keys))</span></li>"
        }.joined()
        return """
        <section data-step="close" hidden>
        <ol>\(rows)</ol>
        <p>\(escape(Strings.guideDetail(.close)[language]))</p>
        \(hint.map { "<p>\(escape($0))</p>" } ?? "")
        </section>
        """
    }

    private static func kbd(_ keys: String) -> String {
        keys.map { "<kbd>\(escape(String($0)))</kbd>" }.joined()
    }

    private static func name(_ step: GuideStep) -> String {
        switch step {
        case .palette: "palette"
        case .split: "split"
        case .open: "open"
        case .hint: "hint"
        case .back: "back"
        case .close: "close"
        }
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
