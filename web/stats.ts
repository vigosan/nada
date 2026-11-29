export const RELEASES_API = "https://api.github.com/repos/vigosan/nada/releases?per_page=100";

export type StatsAsset = { name: string; download_count: number };

export type StatsRelease = {
  tag_name: string;
  published_at: string | null;
  prerelease?: boolean;
  assets?: StatsAsset[];
};

export type Day = { date: string; downloads: number; estimated?: true };

export type Version = { version: string; downloads: number };

export type Week = { week: string; downloads: number };

export type Stats = { days: Day[]; versions: Version[] };

const DAY_MS = 86_400_000;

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

const dateOf = (ms: number) => new Date(ms).toISOString().slice(0, 10);

const mondayOf = (date: string) => {
  const ms = Date.parse(date);
  return dateOf(ms - ((new Date(ms).getUTCDay() + 6) % 7) * DAY_MS);
};

function rebuild(releases: StatsRelease[], today: string): Day[] {
  const list = published(releases);
  const end = Date.parse(today) + DAY_MS;
  const perDay = new Map<string, number>();
  list.forEach((release, i) => {
    const total = releaseDownloads(release);
    const from = Date.parse(release.published_at);
    const to = i + 1 < list.length ? Date.parse(list[i + 1].published_at) : end;
    const span = Math.max(to - from, 1);
    for (let t = from; t < to; ) {
      const next = Math.min(to, Math.floor(t / DAY_MS) * DAY_MS + DAY_MS);
      const date = dateOf(t);
      perDay.set(date, (perDay.get(date) ?? 0) + (total * (next - t)) / span);
      t = next;
    }
  });
  let running = 0;
  return [...perDay.entries()]
    .filter(([date]) => date < today)
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([date, day]) => {
      running += day;
      return { date, downloads: Math.round(running), estimated: true as const };
    });
}

export function snapshot(releases: StatsRelease[], now: string): Stats {
  const today = now.slice(0, 10);
  const total = published(releases).reduce((sum, r) => sum + releaseDownloads(r), 0);
  return { days: [...rebuild(releases, today), { date: today, downloads: total }], versions: versions(releases, 8) };
}

export function totalDownloads(stats: Stats): number {
  return stats.days[stats.days.length - 1].downloads;
}

export function downloadsInLast(days: Day[], count: number): number {
  const last = days.at(-1);
  if (!last) return 0;
  const cutoff = dateOf(Date.parse(last.date) - count * DAY_MS);
  const start = days.filter((d) => d.date <= cutoff).at(-1) ?? days[0];
  return last.downloads - start.downloads;
}

export function weeklyDownloads(days: Day[]): Week[] {
  if (days.length === 0) return [];
  const endOfWeek = new Map<string, number>();
  for (const d of days) endOfWeek.set(mondayOf(d.date), d.downloads);
  const weeks: Week[] = [];
  let before = 0;
  const last = Date.parse(mondayOf(days[days.length - 1].date));
  for (let ms = Date.parse(mondayOf(days[0].date)); ms <= last; ms += 7 * DAY_MS) {
    const week = dateOf(ms);
    const total = endOfWeek.get(week) ?? before;
    weeks.push({ week, downloads: total - before });
    before = total;
  }
  return weeks;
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
    return snapshot(releases, new Date().toISOString());
  } catch (error) {
    console.error(`Stats request failed: ${error}`);
    return null;
  }
}
