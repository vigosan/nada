import { Changelog } from "@/components/Changelog";
import { metadataFor } from "@/components/metadata";
import { content } from "@/content";

export const metadata = metadataFor(content.es, "changelog", content.es.changelog.title);

export default function Page() {
  return <Changelog c={content.es} />;
}
