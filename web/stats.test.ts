import { afterEach, describe, expect, it, vi } from "vitest";
import { downloadsInLast, fetchStats, RELEASES_API, snapshot, type StatsRelease, totalDownloads, weeklyDownloads } from "./stats";

const releases: StatsRelease[] = [
  { tag_name: "v0.1.2", published_at: "2026-11-23T13:47:09Z", assets: [{ name: "Nada.zip", download_count: 4 }] },
  { tag_name: "v0.1.1", published_at: "2026-11-18T07:30:11Z", assets: [{ name: "Nada.zip", download_count: 4 }] },
  { tag_name: "v0.1.0", published_at: "2026-11-18T07:21:24Z", prerelease: true, assets: [{ name: "Nada.zip", download_count: 3 }] },
];

describe("snapshot", () => {
  it("adds up every release's zip, prereleases included, since each one was a real download of the app", () => {
    expect(totalDownloads(snapshot(releases, "2026-11-29T10:00:00Z"))).toBe(11);
  });

  it("counts only the zip, so a stray file attached to a release never inflates the figure", () => {
    const extra = [{ ...releases[0], assets: [...releases[0].assets!, { name: "Nada.zip.sig", download_count: 50 }] }];
    expect(totalDownloads(snapshot(extra, "2026-11-29T10:00:00Z"))).toBe(4);
  });

  it("marks every past day as rebuilt, because GitHub only keeps each release's running total", () => {
    const stats = snapshot(releases, "2026-11-29T10:00:00Z");
    expect(stats.days.slice(0, -1).every((d) => d.estimated)).toBe(true);
    expect(stats.days.at(-1)).toEqual({ date: "2026-11-29", downloads: 11 });
  });

  it("lists stable versions newest first, leaving the prerelease out of the table", () => {
    expect(snapshot(releases, "2026-11-29T10:00:00Z").versions).toEqual([
      { version: "v0.1.2", downloads: 4 },
      { version: "v0.1.1", downloads: 4 },
    ]);
  });
});

describe("windows of time", () => {
  const days = [
    { date: "2026-11-16", downloads: 2 },
    { date: "2026-11-20", downloads: 5 },
    { date: "2026-11-29", downloads: 11 },
  ];

  it("counts the downloads of the last seven days against the last day before that window", () => {
    expect(downloadsInLast(days, 7)).toBe(6);
  });

  it("counts every download when the window reaches back before the first release, since all of them happened inside it", () => {
    expect(downloadsInLast(days, 30)).toBe(11);
  });

  it("buckets downloads into Monday weeks with no gaps, so a quiet week shows as an empty bar instead of vanishing", () => {
    expect(weeklyDownloads(days)).toEqual([
      { week: "2026-11-16", downloads: 5 },
      { week: "2026-11-23", downloads: 6 },
    ]);
  });
});

describe("fetchStats", () => {
  afterEach(() => {
    vi.unstubAllGlobals();
    vi.restoreAllMocks();
  });

  it("reads Nada's public GitHub releases, where the app and its updates are downloaded from", async () => {
    const fetch = vi.fn(async () => Response.json(releases));
    vi.stubGlobal("fetch", fetch);
    expect(totalDownloads((await fetchStats())!)).toBe(11);
    expect(fetch).toHaveBeenCalledWith(RELEASES_API, expect.objectContaining({ next: { revalidate: 3600 } }));
    expect(RELEASES_API).toContain("repos/vigosan/nada/releases");
  });

  it("returns nothing when GitHub fails, so the page hides the figures instead of showing a zero", async () => {
    vi.stubGlobal("fetch", vi.fn(async () => new Response("rate limited", { status: 403 })));
    vi.spyOn(console, "error").mockImplementation(() => {});
    expect(await fetchStats()).toBeNull();
  });

  it("returns nothing when there is no release yet, since a total of zero would be invented", async () => {
    vi.stubGlobal("fetch", vi.fn(async () => Response.json([])));
    vi.spyOn(console, "error").mockImplementation(() => {});
    expect(await fetchStats()).toBeNull();
  });
});
