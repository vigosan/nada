import type { Content } from "@/content";
import { type Stats, totalDownloads } from "@/stats";
import { link } from "./Page";
import { formatter } from "./Stats";

export function HeroStats({ c, stats }: { c: Content; stats: Stats }) {
  const format = formatter(c.lang);
  const total = totalDownloads(stats);
  const label = new Intl.PluralRules(c.lang).select(total) === "one" ? c.home.downloads.one : c.home.downloads.other;

  return (
    <p
      data-testid="hero-stats"
      className="inline-flex flex-wrap items-center justify-center gap-x-2.5 gap-y-1 rounded-full border border-line px-3.5 py-1.5 text-[0.8125rem] text-dim"
    >
      <span>
        <b data-testid="hero-stats-total" className="font-semibold tabular-nums text-ink">
          {format.number(total)}
        </b>{" "}
        {label}
      </span>
      <a data-testid="hero-stats-link" href={c.routes.stats} className={`${link} -my-1.5 inline-block py-1.5`}>
        {c.footer.stats} →
      </a>
    </p>
  );
}
