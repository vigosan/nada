import type { Content } from "@/content";
import { RELEASES } from "@/releases";
import { Page } from "./Page";

function Note({ text }: { text: string }) {
  return (
    <p>
      {text.split("`").map((part, index) =>
        index % 2 === 1 ? (
          <code key={index} className="font-mono text-sm text-ink">
            {part}
          </code>
        ) : (
          part
        ),
      )}
    </p>
  );
}

export function Changelog({ c }: { c: Content }) {
  const day = new Intl.DateTimeFormat(c.lang, { dateStyle: "long", timeZone: "UTC" });
  return (
    <Page c={c} current="changelog">
      <article className="flex flex-col gap-12">
        <h1 className="text-2xl font-medium text-ink">{c.changelog.title}</h1>
        {RELEASES.map((release) => (
          <section key={release.version} id={release.version} className="flex scroll-mt-12 flex-col gap-4">
            <div className="flex items-baseline gap-3">
              <h2 className="text-lg font-medium text-ink">{release.version}</h2>
              <time dateTime={release.date} className="text-sm text-dim">
                {day.format(new Date(release.date))}
              </time>
            </div>
            {release.notes[c.lang].map((text) => (
              <Note key={text} text={text} />
            ))}
          </section>
        ))}
      </article>
    </Page>
  );
}
