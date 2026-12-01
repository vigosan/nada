export const RELEASES_API = "https://api.github.com/repos/vigosan/nada/releases?per_page=100";

export type StatsAsset = { name: string; download_count: number };

export type StatsRelease = {
  tag_name: string;
  published_at: string | null;
  prerelease?: boolean;
  assets?: StatsAsset[];
};

export type Version = { version: string; downloads: number };

export type Stats = { total: number; versions: Version[] };

export function releaseDownloads(release: StatsRelease): number {
  return (release.assets ?? []).filter((a) => a.name.endsWith(".zip")).reduce((total, a) => total + a.download_count, 0);
}

const published = (releases: StatsRelease[]) =>
  releases
    .filter((r): r is StatsRelease & { published_at: string } => r.published_at !== null)
    .sort((a, b) => a.published_at.localeCompare(b.published_at));

export function versions(releases: StatsRelease[], limit: number): Version[] {
  return published(releases)
    .filter((r) => !r.prerelease)
    .map((r) => ({ version: r.tag_name, downloads: releaseDownloads(r) }))
    .reverse()
    .slice(0, limit);
}

export function snapshot(releases: StatsRelease[]): Stats {
  return { total: published(releases).reduce((sum, r) => sum + releaseDownloads(r), 0), versions: versions(releases, 8) };
}

export async function fetchStats(): Promise<Stats | null> {
  try {
    const response = await fetch(RELEASES_API, { headers: { Accept: "application/vnd.github+json" }, next: { revalidate: 3600 } });
    if (!response.ok) {
      console.error(`Stats request failed: ${response.status} ${await response.text()}`);
      return null;
    }
    const releases = (await response.json()) as StatsRelease[];
    if (!Array.isArray(releases) || published(releases).length === 0) {
      console.error("Stats request returned no releases");
      return null;
    }
    return snapshot(releases);
  } catch (error) {
    console.error(`Stats request failed: ${error}`);
    return null;
  }
}
