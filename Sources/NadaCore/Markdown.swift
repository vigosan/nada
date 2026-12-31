public enum Markdown {
    public static let script = #"""
    (() => {
      \#(ReadabilityScript.source)
      const BLOCKS = "ADDRESS,ARTICLE,ASIDE,BLOCKQUOTE,DD,DETAILS,DIV,DL,DT,FIELDSET,FIGCAPTION,FIGURE,FOOTER,FORM,H1,H2,H3,H4,H5,H6,HEADER,HR,LI,MAIN,NAV,OL,P,PRE,SECTION,SUMMARY,TABLE,TR,UL";
      const SKIPPED = "SCRIPT,STYLE,NOSCRIPT,TEMPLATE,IFRAME,OBJECT,EMBED,SVG,CANVAS,VIDEO,AUDIO,INPUT,SELECT,TEXTAREA,DIALOG:not([open])";
      const MARKS = { STRONG: "**", B: "**", EM: "*", I: "*", DEL: "~~", S: "~~" };

      let article = null;
      try { article = new Readability(document.cloneNode(true), { serializer: (el) => el }).parse(); } catch (error) {}
      if ((article?.textContent || "").trim().length < \#(Reader.minimumText)) article = null;
      const root = article ? article.content : document.body;

      const isShown = (el) => {
        if (el.matches(SKIPPED) || el.localName === "svg") return false;
        if (article) return true;
        const style = getComputedStyle(el);
        return style.display !== "none" && style.visibility !== "hidden";
      };
      const absolute = (address) => {
        try {
          const url = new URL(address, document.baseURI);
          return /^(https?|mailto|tel|file):$/.test(url.protocol) ? url.href.replace(/\(/g, "%28").replace(/\)/g, "%29") : null;
        } catch (error) { return null; }
      };
      const escaped = (text) => text.replace(/\s+/g, " ").replace(/[\\`*\[\]<]/g, "\\$&").replace(/(^|\W)_|_(?=\W|$)/g, (match) => match.replace("_", "\\_"));
      const oneLine = (text) => text.replace(/\s+/g, " ").trim();
      const around = (text, open, close) => {
        const [, before, inside, after] = text.match(/^(\s*)([^]*?)(\s*)$/);
        return inside ? before + open + inside + close + after : text;
      };
      const inner = (el) => [...el.childNodes].map(inline).join("");

      function inline(node) {
        if (node.nodeType === Node.TEXT_NODE) return escaped(node.data);
        if (node.nodeType !== Node.ELEMENT_NODE || !isShown(node)) return "";
        const tag = node.tagName;
        if (tag === "BR") return "\n";
        if (tag === "IMG") {
          const source = absolute(node.getAttribute("src") || "data:");
          return source ? `![${oneLine(escaped(node.alt))}](${source})` : "";
        }
        if (/^(CODE|KBD|SAMP)$/.test(tag)) {
          const code = node.textContent;
          return code.includes("`") ? "`` " + code + " ``" : around(code, "`", "`");
        }
        const text = inner(node);
        if (tag === "A") {
          const target = node.hasAttribute("href") ? absolute(node.getAttribute("href")) : null;
          return target ? around(text.replace(/\s+/g, " "), "[", `](${target})`) : text;
        }
        if (MARKS[tag]) return around(text, MARKS[tag], MARKS[tag]);
        return node.matches(BLOCKS + ",TD,TH") ? ` ${text} ` : text;
      }

      function paragraphs(text) {
        return text.split(/\n\s*\n/)
          .map((part) => part.split("\n").map(oneLine).filter(Boolean).join("  \n"))
          .filter(Boolean)
          .map((part) => part.replace(/^(\d+)([.)]\s)/, "$1\\$2").replace(/^(#{1,6}\s|[>+-])/, "\\$1"));
      }

      function blocks(parent) {
        const found = [];
        let run = "";
        const flush = () => { found.push(...paragraphs(run)); run = ""; };
        for (const node of parent.childNodes) {
          const isElement = node.nodeType === Node.ELEMENT_NODE;
          if (!isElement || node.tagName === "A" || !(node.matches(BLOCKS) || node.querySelector(BLOCKS))) {
            run += inline(node);
          } else if (isShown(node)) {
            flush();
            found.push(...block(node));
          }
        }
        flush();
        return found;
      }

      function block(el) {
        const tag = el.tagName;
        if (/^H[1-6]$/.test(tag)) {
          const text = oneLine(inner(el));
          return text ? ["#".repeat(Number(tag[1])) + " " + text] : [];
        }
        if (tag === "HR") return ["---"];
        if (tag === "PRE") {
          const code = el.textContent.replace(/\n$/, "");
          const names = [el, ...el.querySelectorAll("code")].map((part) => part.className).join(" ");
          const fence = code.includes("```") ? "````" : "```";
          return [fence + (names.match(/\blang(?:uage)?-([\w+#-]+)/)?.[1] || "") + "\n" + code + "\n" + fence];
        }
        if (tag === "BLOCKQUOTE") {
          const text = blocks(el).join("\n\n");
          return text ? [text.split("\n").map((line) => line ? "> " + line : ">").join("\n")] : [];
        }
        if (tag === "UL" || tag === "OL") return list(el);
        if (tag === "TABLE" && el.querySelector("th") && !el.querySelector("table")) return table(el);
        return blocks(el);
      }

      function list(el) {
        let number = el.start ?? 1;
        const items = [...el.children].filter(isShown).map((item) => {
          const text = blocks(item).reduce((all, next) => all ? all + (/^(- |\d+\. )/.test(next) ? "\n" : "\n\n") + next : next, "");
          if (!text) return "";
          const marker = el.tagName === "OL" ? `${number++}. ` : "- ";
          return marker + text.split("\n").map((line, index) => index && line ? " ".repeat(marker.length) + line : line).join("\n");
        }).filter(Boolean);
        return items.length ? [items.join("\n")] : [];
      }

      function table(el) {
        const rows = [...el.rows].filter(isShown).map((row) => [...row.cells].filter(isShown).map((cell) => oneLine(inner(cell)).replace(/\|/g, "\\|")));
        const width = Math.max(0, ...rows.map((row) => row.length));
        if (!width) return [];
        const line = (cells) => "| " + Array.from({ length: width }, (_, index) => cells[index] || "").join(" | ") + " |";
        const [head, ...body] = rows;
        return [[line(head), line(Array(width).fill("---")), ...body.map(line)].join("\n")];
      }

      const title = oneLine(escaped(article?.title || document.title));
      const heading = title ? ["# " + title] : [];
      const body = root ? blocks(root) : [];
      if (heading.length && body[0] === heading[0]) body.shift();
      return [...heading, `<${location.href}>`, ...body].join("\n\n");
    })()
    """#
}
