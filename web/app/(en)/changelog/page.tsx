import { Changelog } from "@/components/Changelog";
import { metadataFor } from "@/components/metadata";
import { content } from "@/content";

export const metadata = metadataFor(content.en, "changelog", content.en.changelog.title);

export default function Page() {
  return <Changelog c={content.en} />;
}
