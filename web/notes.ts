import { readFileSync, writeFileSync } from "node:fs";
import { markdownFor, withNotes } from "./releases.ts";

const [target] = process.argv.slice(2);
if (target.endsWith(".xml")) writeFileSync(target, withNotes(readFileSync(target, "utf8")));
else console.log(markdownFor(target));
