import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { Download } from "./components/Download";
import { Home } from "./components/Home";
import { content, REPO } from "./content";

describe("home", () => {
  it("shows the demo before the explanations, so the browser is seen before it is described", () => {
    const html = renderToStaticMarkup(<Home c={content.en} />);
    expect(html.indexOf('data-testid="demo"')).toBeGreaterThan(-1);
    expect(html.indexOf('data-testid="demo"')).toBeLessThan(html.indexOf(content.en.home.sections[0].title));
  });

  it("keeps the demo inside the page column, so the window lines up with the header instead of spilling past it", () => {
    const html = renderToStaticMarkup(<Home c={content.en} />);
    const before = html.slice(0, html.indexOf('data-testid="demo"'));
    const wrapper = before.slice(before.lastIndexOf("<div", before.lastIndexOf("<div") - 1));
    expect(wrapper).not.toMatch(/-mx-/);
  });

  it("links the Spanish page from the English one, so nobody is stuck in the wrong language", () => {
    const html = renderToStaticMarkup(<Home c={content.en} />);
    expect(html).toContain('href="/es"');
  });
});

describe("what other browsers don't do", () => {
  it("comes right after the demo, so the reasons to switch are read before the general tour", () => {
    for (const c of [content.en, content.es]) {
      const html = renderToStaticMarkup(<Home c={c} />);
      const unique = html.indexOf('data-testid="unique"');
      expect(unique).toBeGreaterThan(html.indexOf('data-testid="demo"'));
      expect(unique).toBeLessThan(html.indexOf(c.home.sections[0].title));
    }
  });

  it("shows every item with its keys, so each claim can be tried the moment Nada is open", () => {
    for (const c of [content.en, content.es]) {
      const html = renderToStaticMarkup(<Home c={c} />);
      const unique = html.slice(html.indexOf('data-testid="unique"'), html.indexOf(c.home.sections[0].title));
      expect(c.home.unique.items.length).toBeGreaterThanOrEqual(4);
      for (const item of c.home.unique.items) expect(unique).toContain(item.title);
      expect(unique).toContain(">⇧⌘F</kbd>");
    }
  });

  it("shows a real video filling the window, because a video without the page around it is hard to picture from words", () => {
    for (const c of [content.en, content.es]) {
      const html = renderToStaticMarkup(<Home c={c} />);
      const unique = html.slice(html.indexOf('data-testid="unique"'), html.indexOf(c.home.sections[0].title));
      expect(unique).toContain('data-testid="video-shot"');
      expect(unique).toContain(`alt="${c.home.unique.shot}"`);
    }
  });
});

describe("demo", () => {
  it("makes every palette command a button, so a visitor without a keyboard can still run one", () => {
    const html = renderToStaticMarkup(<Home c={content.en} />);
    expect(html.match(/<button[^>]*data-testid="demo-item"/g)).toHaveLength(4);
  });
});

describe("screenshot", () => {
  it("shows the real app with two pages side by side next to the panes explanation, so splitting is seen and not only described", () => {
    for (const c of [content.en, content.es]) {
      const html = renderToStaticMarkup(<Home c={c} />);
      const panes = c.home.sections.find((section) => "shot" in section)!;
      const next = c.home.sections[c.home.sections.indexOf(panes) + 1];
      const shot = html.indexOf('data-testid="panes-shot"');
      expect(shot).toBeGreaterThan(html.indexOf(panes.title));
      expect(shot).toBeLessThan(html.indexOf(next.title));
      expect(html).toContain(`alt="${"shot" in panes && panes.shot}"`);
    }
  });
});

describe("page frame", () => {
  it("links privacy and support from every page footer, in the page's own language", () => {
    const html = renderToStaticMarkup(<Home c={content.es} />);
    expect(html).toContain('href="/es/privacidad"');
    expect(html).toContain('href="/es/soporte"');
  });

  it("links the source code, since the repository is public and people will want to read it", () => {
    const html = renderToStaticMarkup(<Home c={content.en} />);
    expect(html).toContain(`href="${REPO}"`);
  });

  it("lets the visitor switch between system, light and dark", () => {
    const html = renderToStaticMarkup(<Home c={content.en} />);
    expect(html).toContain(`aria-label="${content.en.theme.system}"`);
  });

  it("lets the demo window follow the page theme, because the app itself follows the system", () => {
    const html = renderToStaticMarkup(<Home c={content.en} />);
    expect(html).toContain('data-testid="demo-window"');
    expect(html).not.toContain('data-testid="demo-window" data-theme');
  });

  it("shows the reload shortcut as a key in the config section, so editing the file does not look like it needs a restart", () => {
    const html = renderToStaticMarkup(<Home c={content.en} />);
    const config = html.slice(html.indexOf(content.en.home.configTitle), html.indexOf('data-testid="closing"'));
    expect(config).toContain(">⇧⌘,</kbd>");
  });
});

describe("download", () => {
  it("says the download is coming instead of offering a dead link while there is no release", () => {
    const html = renderToStaticMarkup(<Download home={content.en.home} url={null} />);
    expect(html).toContain('data-testid="download-soon"');
    expect(html).not.toContain("<a ");
  });

  it("marks the download button with a downward arrow, like every other app of the family, so it reads as a download and not a link", () => {
    const html = renderToStaticMarkup(<Download home={content.en.home} url="https://example.com/Nada.zip" />);
    expect(html).toMatch(/<a data-testid="download"[^>]*><svg[^>]*aria-hidden/);
  });

  it("keeps the system requirement under the button as a meta line, so it is read before downloading", () => {
    const html = renderToStaticMarkup(<Download home={content.es.home} url="https://example.com/Nada.zip" />);
    expect(html).toMatch(new RegExp(`data-testid="download-meta"[^>]*><span>${content.es.home.requirements}</span>`));
  });

  it("offers the download once a release exists", () => {
    const html = renderToStaticMarkup(<Download home={content.en.home} url="https://example.com/Nada.dmg" />);
    expect(html).toContain('href="https://example.com/Nada.dmg"');
    expect(html).toContain(content.en.home.download);
  });
});
