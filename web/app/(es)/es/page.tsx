import { Home } from "@/components/Home";
import { metadataFor } from "@/components/metadata";
import { content } from "@/content";
import { fetchStats } from "@/stats";

export const metadata = metadataFor(content.es, "home");

export default async function Page() {
  return <Home c={content.es} stats={await fetchStats()} />;
}
