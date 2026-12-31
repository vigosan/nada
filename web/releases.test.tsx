import { readFileSync } from "node:fs";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { Changelog } from "./components/Changelog";
import { content, LANGS } from "./content";
import { markdownFor, RELEASES, withNotes } from "./releases";

const feed = readFileSync(new URL("public/appcast.xml", import.meta.url), "utf8");
const item = (version: string) => `<item>
            <title>${version}</title>
            <sparkle:shortVersionString>${version}</sparkle:shortVersionString>
        </item>`;

describe("release notes", () => {
  it("lists every version newest first in both languages, so the latest change is the first thing anyone reads", () => {
    const numbers = RELEASES.map((release) => release.version);
    expect(numbers).toEqual([...numbers].sort((a, b) => b.localeCompare(a, "en", { numeric: true })));
    for (const release of RELEASES) {
      expect(release.notes.en.length).toBeGreaterThan(0);
      expect(release.notes.es).toHaveLength(release.notes.en.length);
    }
  });

  it("refuses a version without notes, so no release goes out unexplained", () => {
    expect(() => markdownFor("99.0.0")).toThrow("99.0.0");
    expect(() => withNotes(item("99.0.0"))).toThrow("99.0.0");
  });

  it("tells GitHub's readers which macOS they need, since they download without passing through the site", () => {
    expect(markdownFor("0.2.0")).toContain(content.es.home.requirements);
    expect(markdownFor("0.2.0")).toContain("`nada markdown`");
  });
});

describe("update feed", () => {
  it("carries the notes in both languages, so the update window explains itself in the reader's own", () => {
    const xml = withNotes(item("0.2.0"));
    expect(xml).toContain('<description xml:lang="en">');
    expect(xml).toContain('<description xml:lang="es">');
    expect(xml).toContain("<code>nada markdown</code>");
  });

  it("can be filled in twice without repeating the notes, since every release rewrites the whole feed", () => {
    const once = withNotes(item("0.2.0"));
    expect(withNotes(once)).toBe(once);
  });

  it("is published with the current notes, so a corrected note does not stay old in the update window", () => {
    expect(withNotes(feed)).toBe(feed);
  });
});

describe("changelog page", () => {
  it("shows every version with its notes and an address of its own, so a version can be linked", () => {
    for (const lang of LANGS) {
      const html = renderToStaticMarkup(<Changelog c={content[lang]} />);
      for (const release of RELEASES) expect(html).toContain(`id="${release.version}"`);
      expect(html).toContain(">nada markdown</code>");
    }
  });

  it("is linked from the foot of every page, since nothing else on the site mentions it", () => {
    for (const lang of LANGS) {
      const html = renderToStaticMarkup(<Changelog c={content[lang]} />);
      expect(html.match(/<a data-testid="footer-changelog"[^>]*>/)?.[0]).toContain(`href="${content[lang].routes.changelog}"`);
    }
  });
});
