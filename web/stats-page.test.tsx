import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import sitemap from "./app/sitemap";
import { Page } from "./components/Page";
import { StatsPage } from "./components/Stats";
import { content, LANGS, SITE_URL } from "./content";
import type { Stats } from "./stats";

const stats: Stats = {
  total: 11,
  versions: [
    { version: "v0.1.2", downloads: 4 },
    { version: "v0.1.1", downloads: 4 },
  ],
};

const text = (html: string, testid: string) => {
  const match = html.match(new RegExp(`data-testid="${testid}"[^>]*>([^<]*)<`));
  expect(match, `${testid} not found`).not.toBeNull();
  return match?.[1];
};

const page = (s: Stats | null, lang: "en" | "es" = "es") => renderToStaticMarkup(<StatsPage c={content[lang]} stats={s} />);

describe("stats page", () => {
  it("heads with the total downloads, the figure the hero pill also shows", () => {
    expect(text(page(stats), "stats-total")).toBe("11");
  });

  it("names what the big number counts right above it, as downloads, since installs and updates are the same file and cannot be told apart", () => {
    for (const lang of LANGS) {
      const html = page(stats, lang);
      const label = text(html, "stats-total-label");
      expect(label, lang).toBe(content[lang].stats.total);
      expect(label, lang).toMatch(lang === "es" ? /descargas/i : /downloads/i);
      expect(label, lang).not.toMatch(/install|user|people|new|usuari|persona|nuev/i);
      expect(html.indexOf("stats-total-label"), lang).toBeLessThan(html.indexOf('data-testid="stats-total"'));
    }
  });

  it("says in the lede that a first install and each automatic update download the same Nada.zip, so nobody reads the total as people", () => {
    expect(content.en.stats.lede).toMatch(/Nada\.zip/);
    expect(content.en.stats.lede).toMatch(/install/);
    expect(content.en.stats.lede).toMatch(/update/);
    expect(content.es.stats.lede).toMatch(/Nada\.zip/);
    expect(content.es.stats.lede).toMatch(/instala/);
    expect(content.es.stats.lede).toMatch(/actualiza/);
  });

  it("groups thousands, since Spanish leaves four-digit numbers ungrouped and they read as a year", () => {
    const big = { ...stats, total: 1200 };
    expect(text(page(big), "stats-total")).toBe("1.200");
    expect(text(page(big, "en"), "stats-total")).toBe("1,200");
  });

  it("shows no recent-days figures, weekly chart or start date, since GitHub keeps no daily history and any of them would be an estimate", () => {
    for (const lang of LANGS) {
      const html = page(stats, lang);
      expect(html, lang).not.toContain("stats-week");
      expect(html, lang).not.toContain("stats-month");
      expect(html, lang).not.toContain("stats-weekly");
      expect(html, lang).not.toContain(`role="img"`);
      expect(html, lang).not.toMatch(/estimat|estimaci/i);
      expect(text(html, "stats-total-label"), lang).not.toContain("{date}");
    }
  });

  it("lists each version with its downloads, newest first", () => {
    const html = page(stats);
    expect(html.indexOf("v0.1.2")).toBeLessThan(html.indexOf("v0.1.1"));
    expect(text(html, "stats-version-v0.1.2")).toBe("4");
  });

  it("says plainly that updates are counted too, so nobody reads downloads as people", () => {
    for (const lang of LANGS) expect(content[lang].stats.how.join(" "), lang).toMatch(lang === "es" ? /actualiza/ : /update/);
  });

  it("explains under how it is counted that the total also includes test and older versions, so nobody expects the table rows to add up to it", () => {
    const sentence = {
      en: "The total includes test (pre-release) versions and older versions; the table lists only the latest stable ones.",
      es: "El total incluye las versiones de prueba (preliminares) y las versiones antiguas; la tabla solo muestra las últimas versiones estables.",
    };
    for (const lang of LANGS) expect(page(stats, lang), lang).toContain(`<span>${sentence[lang]}</span>`);
  });

  it("shows a calm message and no figures when GitHub cannot be reached, rather than a made-up zero", () => {
    for (const lang of LANGS) {
      const html = page(null, lang);
      expect(text(html, "stats-error")).toBe(content[lang].stats.error);
      expect(html).not.toContain("stats-total");
    }
  });

  it("links the stats page from the footer of every page in both languages", () => {
    for (const lang of LANGS) {
      const html = renderToStaticMarkup(
        <Page c={content[lang]} current="home">
          {null}
        </Page>,
      );
      expect(html, lang).toContain(`href="${content[lang].routes.stats}"`);
      expect(html, lang).toContain(`>${content[lang].footer.stats}</a>`);
    }
  });

  it("serves the page at /stats and /es/estadisticas, a Spanish slug like the other Spanish pages, and lists both in the sitemap", () => {
    expect(content.en.routes.stats).toBe("/stats");
    expect(content.es.routes.stats).toBe("/es/estadisticas");
    const urls = sitemap().map((entry) => entry.url);
    expect(urls).toContain(`${SITE_URL}/stats`);
    expect(urls).toContain(`${SITE_URL}/es/estadisticas`);
  });
});
