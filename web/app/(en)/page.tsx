import { Home } from "@/components/Home";
import { metadataFor } from "@/components/metadata";
import { content } from "@/content";
import { fetchStats } from "@/stats";

export const metadata = metadataFor(content.en, "home");

export default async function Page() {
  return <Home c={content.en} stats={await fetchStats()} />;
}
