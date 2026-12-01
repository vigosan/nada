import { afterEach, describe, expect, it, vi } from "vitest";
import { fetchStats, RELEASES_API, snapshot, type StatsRelease } from "./stats";

const releases: StatsRelease[] = [
  { tag_name: "v0.1.2", published_at: "2026-11-23T13:47:09Z", assets: [{ name: "Nada.zip", download_count: 4 }] },
  { tag_name: "v0.1.1", published_at: "2026-11-18T07:30:11Z", assets: [{ name: "Nada.zip", download_count: 4 }] },
  { tag_name: "v0.1.0", published_at: "2026-11-18T07:21:24Z", prerelease: true, assets: [{ name: "Nada.zip", download_count: 3 }] },
];

describe("snapshot", () => {
  it("adds up every release's zip, prereleases included, since each one was a real download of the app", () => {
    expect(snapshot(releases).total).toBe(11);
  });

  it("counts only the zip, so a stray file attached to a release never inflates the figure", () => {
    const extra = [{ ...releases[0], assets: [...releases[0].assets!, { name: "Nada.zip.sig", download_count: 50 }] }];
    expect(snapshot(extra).total).toBe(4);
  });

  it("keeps only the real running totals and no per-day history, since GitHub stores nothing more and anything else would be an estimate", () => {
    expect(Object.keys(snapshot(releases)).sort()).toEqual(["total", "versions"]);
  });

  it("lists stable versions newest first, leaving the prerelease out of the table", () => {
    expect(snapshot(releases).versions).toEqual([
      { version: "v0.1.2", downloads: 4 },
      { version: "v0.1.1", downloads: 4 },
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
    expect((await fetchStats())?.total).toBe(11);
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
