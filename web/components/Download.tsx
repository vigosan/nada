import type { Content } from "@/content";
import { button } from "./Page";

const pill = "inline-flex items-center rounded-lg px-5 py-2.5 font-medium";

function ArrowDown() {
  return (
    <svg viewBox="0 0 24 24" width={18} height={18} fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d="M12 4v12m0 0-5-5m5 5 5-5M5 20h14" />
    </svg>
  );
}

export function Download({ home, url }: { home: Content["home"]; url: string | null }) {
  return (
    <div className="flex flex-col items-center gap-3">
      {url ? (
        <a data-testid="download" href={url} className={button}>
          <ArrowDown />
          {home.download}
        </a>
      ) : (
        <p data-testid="download-soon" className={`${pill} border border-line text-ink`}>
          {home.soon}
        </p>
      )}
      <p data-testid="download-meta" className="flex flex-wrap justify-center gap-x-4 font-mono text-xs text-dim">
        <span>{home.requirements}</span>
      </p>
    </div>
  );
}
