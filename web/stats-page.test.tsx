import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import sitemap from "./app/sitemap";
import { Page } from "./components/Page";
import { StatsPage } from "./components/Stats";
import { content, LANGS, SITE_URL } from "./content";
import type { Stats } from "./stats";

const stats: Stats = {
  days: [
    { date: "2026-11-18", downloads: 3, estimated: true },
    { date: "2026-11-21", downloads: 6, estimated: true },
    { date: "2026-11-29", downloads: 11 },
  ],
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
  it("heads with the total downloads on the latest day, the figure the hero pill also shows", () => {
    expect(text(page(stats), "stats-total")).toBe("11");
  });

  it("groups thousands, since Spanish leaves four-digit numbers ungrouped and they read as a year", () => {
    const big = { ...stats, days: [{ date: "2026-11-29", downloads: 1200 }] };
    expect(text(page(big), "stats-total")).toBe("1.200");
    expect(text(page(big, "en"), "stats-total")).toBe("1,200");
  });

  it("shows the downloads of the last seven and thirty days, so a visitor sees whether Nada is still being picked up", () => {
    expect(text(page(stats), "stats-week")).toBe("+5");
    expect(text(page(stats), "stats-month")).toBe("+11");
  });

  it("draws the weekly downloads as a chart", () => {
    expect(page(stats)).toContain('data-testid="stats-weekly"');
  });

  it("lists each version with its downloads, newest first", () => {
    const html = page(stats);
    expect(html.indexOf("v0.1.2")).toBeLessThan(html.indexOf("v0.1.1"));
    expect(text(html, "stats-version-v0.1.2")).toBe("4");
  });

  it("says plainly that updates are counted too, so nobody reads downloads as people", () => {
    for (const lang of LANGS) expect(content[lang].stats.how.join(" "), lang).toMatch(lang === "es" ? /actualiza/ : /update/);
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
