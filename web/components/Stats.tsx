import type { Content, Lang } from "@/content";
import type { Stats } from "@/stats";
import { Page } from "./Page";

const heading = "text-2xl font-semibold tracking-tight text-balance text-ink";

export function formatter(lang: Lang) {
  const number = new Intl.NumberFormat(lang, { useGrouping: "always" } as unknown as Intl.NumberFormatOptions);
  return {
    number: (n: number) => number.format(n),
  };
}

function StatsView({ c, stats }: { c: Content; stats: Stats }) {
  const format = formatter(c.lang);
  return (
    <>
      <section className="flex flex-col gap-3">
        <p data-testid="stats-total-label" className="text-pretty">
          {c.stats.total}
        </p>
        <p data-testid="stats-total" className="text-6xl font-semibold tracking-tight tabular-nums text-ink sm:text-7xl">
          {format.number(stats.total)}
        </p>
      </section>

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
