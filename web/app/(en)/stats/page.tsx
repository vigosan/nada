import { metadataFor } from "@/components/metadata";
import { StatsPage } from "@/components/Stats";
import { content } from "@/content";
import { fetchStats } from "@/stats";

export const metadata = metadataFor(content.en, "stats", content.en.stats.title);

export default async function Page() {
  return <StatsPage c={content.en} stats={await fetchStats()} />;
}
