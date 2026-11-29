import type { Content, Lang } from "@/content";
import { downloadsInLast, type Stats, totalDownloads, type Week, weeklyDownloads } from "@/stats";
import { Page } from "./Page";

const heading = "text-2xl font-semibold tracking-tight text-balance text-ink";
const axis = "fill-dim font-mono text-[22px] sm:text-[11px]";
const figure = "font-mono text-xl font-semibold tabular-nums text-ink";

const W = 720;
const H = 180;
const LEFT = 52;
const RIGHT = 12;
const TOP = 12;
const BOTTOM = 36;

function niceMax(value: number): number {
  const step = 10 ** Math.floor(Math.log10(Math.max(value, 1)));
  const nice = [1, 2, 2.5, 5, 10].map((m) => m * step).find((n) => n * 4 >= value) ?? step * 10;
  return nice * 4;
}

const ticks = (max: number) => [0, 1, 2, 3, 4].map((i) => (max / 4) * i);

export function formatter(lang: Lang) {
  const number = new Intl.NumberFormat(lang, { useGrouping: "always" } as unknown as Intl.NumberFormatOptions);
  return {
    number: (n: number) => number.format(n),
    month: (date: string) => new Date(date).toLocaleDateString(lang, { month: "short", timeZone: "UTC" }),
    day: (date: string) => new Date(date).toLocaleDateString(lang, { day: "numeric", month: "long", timeZone: "UTC" }),
  };
}

type Format = ReturnType<typeof formatter>;

function WeeklyBars({ weeks, label, format }: { weeks: Week[]; label: string; format: Format }) {
  const max = niceMax(Math.max(...weeks.map((w) => w.downloads)));
  const band = (W - LEFT - RIGHT) / weeks.length;
  const bar = Math.min(band * 0.7, 48);
  const y = (v: number) => TOP + (1 - v / max) * (H - TOP - BOTTOM);

  return (
    <svg viewBox={`0 0 ${W} ${H}`} className="h-auto w-full overflow-visible" role="img" aria-label={label}>
      {ticks(max).map((v) => (
        <g key={v}>
          <line x1={LEFT} x2={W - RIGHT} y1={y(v)} y2={y(v)} className="stroke-line" />
          <text x={LEFT - 8} y={y(v) + 4} textAnchor="end" className={axis}>
            {format.number(v)}
          </text>
        </g>
      ))}
      {weeks.map((w, i) => (
        <g key={w.week}>
          <rect x={LEFT + i * band + (band - bar) / 2} y={y(w.downloads)} width={bar} height={y(0) - y(w.downloads)} className="fill-ink">
            <title>{`${format.day(w.week)}: ${format.number(w.downloads)}`}</title>
          </rect>
          {(i === 0 || w.week.slice(0, 7) !== weeks[i - 1].week.slice(0, 7)) && (
            <text x={LEFT + i * band + band / 2} y={H - 6} textAnchor="middle" className={axis}>
              {format.month(w.week)}
            </text>
          )}
        </g>
      ))}
    </svg>
  );
}

function StatsView({ c, stats }: { c: Content; stats: Stats }) {
  const format = formatter(c.lang);
  const days = stats.days;
  return (
    <>
      <section className="flex flex-col gap-3">
        <p data-testid="stats-total" className="text-6xl font-semibold tracking-tight tabular-nums text-ink sm:text-7xl">
          {format.number(totalDownloads(stats))}
        </p>
        <p>{c.stats.total.replace("{date}", format.day(days[0].date))}</p>
        <div className="mt-5 flex flex-wrap gap-x-8 gap-y-2 text-sm">
          <span>
            <b data-testid="stats-week" className={figure}>
              +{format.number(downloadsInLast(days, 7))}
            </b>{" "}
            {c.stats.lastWeek}
          </span>
          <span>
            <b data-testid="stats-month" className={figure}>
              +{format.number(downloadsInLast(days, 30))}
            </b>{" "}
            {c.stats.lastMonth}
          </span>
        </div>
      </section>

      <article data-testid="stats-weekly" className="flex flex-col gap-6">
        <h2 className={heading}>{c.stats.weeklyTitle}</h2>
        <WeeklyBars weeks={weeklyDownloads(days)} label={c.stats.weeklyTitle} format={format} />
      </article>

      <article data-testid="stats-versions" className="flex flex-col gap-6">
        <h2 className={heading}>{c.stats.versionsTitle}</h2>
        <p className="max-w-2xl text-pretty">{c.stats.versionsText}</p>
        <table className="w-full text-sm tabular-nums">
          <thead>
            <tr className="text-xs text-dim">
              <td />
              <th className="pb-2 pl-3 text-right font-medium">{c.stats.versionsDownloads}</th>
            </tr>
          </thead>
          <tbody>
            {stats.versions.map((v) => (
              <tr key={v.version} className="border-t border-line">
                <th className="py-2 text-left font-mono text-xs font-normal text-ink">{v.version}</th>
                <td data-testid={`stats-version-${v.version}`} className="py-2 pl-3 text-right font-mono">
                  {format.number(v.downloads)}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </article>

      <article className="flex flex-col gap-6">
        <h2 className={heading}>{c.stats.howTitle}</h2>
        <ul className="flex flex-col gap-3 leading-relaxed">
          {c.stats.how.map((item, index) => (
            <li key={item} className="sm:grid sm:grid-cols-[2.5rem_1fr]">
              <span className="hidden font-mono text-xs leading-7 tabular-nums text-dim sm:inline">{String(index + 1).padStart(2, "0")}</span>
              <span>{item}</span>
            </li>
          ))}
        </ul>
      </article>
    </>
  );
}

export function StatsPage({ c, stats }: { c: Content; stats: Stats | null }) {
  return (
    <Page c={c} current="stats">
      <section className="flex flex-col gap-5">
        <h1 className="max-w-2xl text-4xl font-semibold tracking-tight text-balance text-ink sm:text-5xl">{c.stats.title}</h1>
        <p className="max-w-xl text-lg text-pretty">{c.stats.lede}</p>
      </section>
      {stats ? <StatsView c={c} stats={stats} /> : <p data-testid="stats-error">{c.stats.error}</p>}
    </Page>
  );
}
