public enum VimKeys {
    public static let openInPaneMessage = "nadaOpenInPane"
    public static let hintsMessage = "nadaHints"
    public static let hideHints = "window.nadaHideHints?.()"

    public static let script = script(except: [])

    public static func setEnabled(_ enabled: Bool) -> String {
        "window.nadaHideHints?.(); window.__nadaVimEnabled = \(enabled); 0"
    }

    public static func script(except sites: [String]) -> String {
        #"""
    (() => {
      if (window.__nadaVimKeys) return;
      window.__nadaVimKeys = true;
      window.__nadaVimEnabled = !\#(SiteExceptions.matchesPage(sites));

      const hintKey = "f";
      const chars = "sadjklewcmpghr";
      const selector = [
        "a[href]", "button", "input:not([type=hidden])", "textarea", "select", "summary",
        "[role=button]", "[role=link]", "[role=tab]", "[role=menuitem]", "[role=checkbox]",
        "[onclick]", "[contenteditable=true]", "[tabindex]:not([tabindex='-1'])",
      ].join(",");
      const modifiers = ["Shift", "Meta", "Control", "Alt", "CapsLock"];
      let hints = null;
      let lastG = 0;

      const takesText = (el) =>
        el.isContentEditable || el.tagName === "TEXTAREA" || el.tagName === "SELECT" ||
        (el.tagName === "INPUT" && !/^(button|submit|reset|checkbox|radio|file|image)$/.test(el.type));

      const typing = () => {
        let el = document.activeElement;
        while (el && el.shadowRoot && el.shadowRoot.activeElement) el = el.shadowRoot.activeElement;
        return !!el && takesText(el);
      };

      const reader = () => document.getElementById("nada-reader");

      const scroller = () => {
        if (reader()) return reader();
        const root = document.scrollingElement || document.documentElement;
        if (root.scrollHeight > root.clientHeight + 1 || root.scrollWidth > root.clientWidth + 1) return root;
        for (let el = document.elementFromPoint(innerWidth / 2, innerHeight / 2); el; el = el.parentElement) {
          if (el.scrollHeight > el.clientHeight + 1 && /auto|scroll/.test(getComputedStyle(el).overflowY)) return el;
        }
        return root;
      };

      const scroll = (left, top, smooth) => scroller().scrollBy({ left, top, behavior: smooth ? "smooth" : "instant" });

      const jump = (toTop) => {
        const el = scroller();
        el.scrollTo({ top: toTop ? 0 : el.scrollHeight, behavior: "instant" });
      };

      const labels = (count) => {
        let length = 1;
        while (chars.length ** length < count) length++;
        return Array.from({ length: count }, (_, index) => {
          let label = "";
          for (let digit = 0, rest = index; digit < length; digit++, rest = Math.floor(rest / chars.length)) {
            label = chars[rest % chars.length] + label;
          }
          return label;
        });
      };

      const visible = (el) => {
        const rect = el.getBoundingClientRect();
        if (rect.width < 3 || rect.height < 3) return false;
        if (rect.bottom <= 0 || rect.right <= 0 || rect.top >= innerHeight || rect.left >= innerWidth) return false;
        const style = getComputedStyle(el);
        return style.visibility !== "hidden" && style.opacity !== "0";
      };

      const showHints = (mode) => {
        const targets = [...(reader()?.shadowRoot ?? document).querySelectorAll(selector)].filter(visible);
        if (!targets.length) return;
        const host = document.createElement("div");
        host.id = "nada-hints";
        host.style.cssText = "position:fixed;inset:0;z-index:2147483647;pointer-events:none";
        const root = host.attachShadow({ mode: "open" });
        const sheet = new CSSStyleSheet();
        sheet.replaceSync(
          "span{position:fixed;font:700 10px/1.3 ui-monospace,Menlo,monospace;text-transform:uppercase;" +
          "color:#13141c;background:#6cc4f2;border-radius:2px;padding:0 3px;box-shadow:0 0 0 1px rgba(19,20,28,.4)}" +
          "span[hidden]{display:none}"
        );
        root.adoptedStyleSheets = [sheet];
        const names = labels(targets.length);
        document.documentElement.append(host);
        const items = targets.map((el, index) => {
          const tag = document.createElement("span");
          tag.textContent = names[index];
          return { el, tag, label: names[index] };
        });
        root.append(...items.map((item) => item.tag));
        const boxes = items.map(({ el, tag }) => {
          const rect = el.getClientRects()[0] || el.getBoundingClientRect();
          return { left: Math.max(0, rect.left), top: Math.max(0, rect.top - 1), width: tag.offsetWidth, height: tag.offsetHeight };
        });
        const row = Math.max(...boxes.map((box) => box.height), 1);
        const placed = new Map();
        boxes.forEach((box, index) => {
          const { top, width, height } = box;
          const line = Math.floor(top / row);
          const near = [line - 1, line, line + 1].flatMap((key) => placed.get(key) ?? [])
            .filter((other) => top < other.bottom && other.top < top + height)
            .sort((a, b) => a.left - b.left);
          let left = box.left;
          for (const other of near) {
            if (left < other.right && other.left < left + width) left = other.right + 1;
          }
          items[index].tag.style.left = left + "px";
          items[index].tag.style.top = top + "px";
          placed.set(line, [...(placed.get(line) ?? []), { left, top, right: left + width, bottom: top + height }]);
        });
        hints = { host, items, typed: "", mode };
        report("shown");
      };

      const report = (what) => webkit.messageHandlers.\#(hintsMessage)?.postMessage(what);

      const hideHints = (reason = "hidden") => {
        hints.host.remove();
        hints = null;
        report(reason);
      };

      window.nadaHideHints = () => hints && hideHints();

      const activate = (el, mode) => {
        if (mode === "pane" && el.href) {
          webkit.messageHandlers.\#(openInPaneMessage).postMessage(el.href);
        } else if (mode === "tab" && el.href) {
          if (!window.open(el.href, "_blank")) location.href = el.href;
        } else if (takesText(el)) {
          el.focus();
        } else {
          el.click();
        }
      };

      const onHintKey = (event) => {
        if (modifiers.includes(event.key)) return;
        const key = event.key.toLowerCase();
        if (key === hintKey) return hideHints();
        if (event.key === "Backspace") hints.typed = hints.typed.slice(0, -1);
        else if (key.length === 1 && chars.includes(key)) hints.typed += key;
        else return hideHints();
        const matching = hints.items.filter((item) => item.label.startsWith(hints.typed));
        hints.items.forEach((item) => (item.tag.hidden = !item.label.startsWith(hints.typed)));
        if (!matching.length) return hideHints();
        if (matching.length === 1 && matching[0].label === hints.typed) {
          const { el } = matching[0];
          const mode = hints.mode;
          hideHints("used");
          activate(el, mode);
        }
      };

      window.addEventListener("scroll", () => hints && hideHints(), true);

      window.addEventListener("keydown", (event) => {
        if (!window.__nadaVimEnabled || !event.isTrusted || event.metaKey || event.ctrlKey || event.altKey) return;
        if (hints) {
          event.preventDefault();
          event.stopImmediatePropagation();
          onHintKey(event);
          return;
        }
        if (typing()) return;
        const smooth = !event.repeat && !matchMedia("(prefers-reduced-motion: reduce)").matches;
        const actions = {
          j: () => scroll(0, 80, smooth),
          k: () => scroll(0, -80, smooth),
          h: () => scroll(-80, 0, smooth),
          l: () => scroll(80, 0, smooth),
          d: () => scroll(0, innerHeight / 2, true),
          u: () => scroll(0, -innerHeight / 2, true),
          G: () => jump(false),
          [hintKey]: () => showHints("click"),
          [hintKey.toUpperCase()]: () => showHints("tab"),
          v: () => showHints("pane"),
          g: () => {
            if (Date.now() - lastG < 600) jump(true);
            lastG = Date.now() - lastG < 600 ? 0 : Date.now();
          },
        };
        if (!Object.hasOwn(actions, event.key)) return;
        actions[event.key]();
        event.preventDefault();
        event.stopImmediatePropagation();
      }, true);
    })();
    """#
    }
}
