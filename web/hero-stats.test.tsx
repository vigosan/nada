import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { HeroStats } from "./components/HeroStats";
import { Home } from "./components/Home";
import { content } from "./content";
import type { Stats } from "./stats";

const stats: Stats = {
  days: [
    { date: "2026-11-18", downloads: 300, estimated: true },
    { date: "2026-11-21", downloads: 900, estimated: true },
    { date: "2026-11-29", downloads: 1299 },
  ],
  versions: [],
};

const render = (s: Stats, lang: "en" | "es" = "es") => renderToStaticMarkup(<HeroStats c={content[lang]} stats={s} />);

const text = (html: string, testid: string) => html.match(new RegExp(`data-testid="${testid}"[^>]*>([^<]*)<`))?.[1];

describe("hero stats", () => {
  it("shows the same total the stats page heads with, thousands grouped so it never reads as a year", () => {
    expect(text(render(stats), "hero-stats-total")).toBe("1.299");
    expect(text(render(stats, "en"), "hero-stats-total")).toBe("1,299");
  });

  it("counts the downloads of the last seven days, the sign that people are still picking Nada up", () => {
    expect(text(render(stats), "hero-stats-week")).toBe("+399");
  });

  it("leaves the weekly figure out when the week brought nothing, since it would read as nobody downloads this next to the button", () => {
    const flat = { ...stats, days: stats.days.map((d) => ({ ...d, downloads: 1299 })) };
    expect(render(flat)).not.toContain("hero-stats-week");
  });

  it("names one download in the singular, so a first download does not read as a typo", () => {
    const one = { ...stats, days: [{ date: "2026-11-29", downloads: 1 }] };
    expect(render(one, "en")).toMatch(new RegExp(`</b> ${content.en.home.downloads.one}(?!s)`));
  });

  it("links the stats page in each language, since the footer alone keeps it out of sight", () => {
    expect(render(stats)).toMatch(new RegExp(`data-testid="hero-stats-link" href="${content.es.routes.stats}"`));
    expect(render(stats, "en")).toMatch(new RegExp(`data-testid="hero-stats-link" href="${content.en.routes.stats}"`));
  });
});

describe("home with stats", () => {
  it("shows the pill under the download button and above the demo, so the count is seen before scrolling", () => {
    const html = renderToStaticMarkup(<Home c={content.en} stats={stats} />);
    const pill = html.indexOf('data-testid="hero-stats"');
    expect(pill).toBeGreaterThan(html.indexOf(content.en.home.download));
    expect(pill).toBeLessThan(html.indexOf('data-testid="demo"'));
  });

  it("leaves the pill out when the figures could not be loaded, rather than showing an empty or zero count", () => {
    expect(renderToStaticMarkup(<Home c={content.en} stats={null} />)).not.toContain("hero-stats");
  });
});
