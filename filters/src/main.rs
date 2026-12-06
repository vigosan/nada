use adblock::lists::{FilterSet, ParseOptions};
use serde_json::Value;
use std::{env, fs, path::Path};

const RULES_PER_FILE: usize = 40_000;
const SEPARATOR: &str = "[^a-zA-Z0-9_.%-]";
const HOST_PREFIX: &str = "^[^:]+:(//)?([^/]+\\.)?";
const COSMETIC_MARKERS: [&str; 5] = ["##", "#@#", "#?#", "#$#", "#%#"];

fn ends_in_separator(line: &str) -> bool {
    let line = line.trim();
    if line.starts_with('!') || line.starts_with('[') || COSMETIC_MARKERS.iter().any(|marker| line.contains(marker)) {
        return false;
    }
    let pattern = line.rfind('$').map_or(line, |options| &line[..options]);
    pattern.ends_with('^')
}

fn content_blocking(lines: &[&str]) -> Vec<Value> {
    let text: String = lines.iter().map(|line| format!("{line}\n")).collect();
    let mut filters = FilterSet::new(true);
    filters.add_filter_list(text, ParseOptions::default());
    let (rules, _) = filters
        .into_content_blocking()
        .expect("filter set keeps the raw rules");
    rules
        .iter()
        .map(|rule| serde_json::to_value(rule).expect("rules serialize to JSON"))
        .collect()
}

fn url_filter(rule: &Value) -> Option<&str> {
    rule["trigger"]["url-filter"].as_str().filter(|filter| *filter != ".*")
}

fn with_url_filter(rule: &Value, filter: String) -> Value {
    let mut rule = rule.clone();
    rule["trigger"]["url-filter"] = Value::from(filter);
    rule
}

fn stop_at_separator(rule: Value) -> Vec<Value> {
    let Some(filter) = url_filter(&rule).filter(|filter| !filter.ends_with('$')) else {
        return vec![rule];
    };
    let host_only = filter
        .strip_prefix(HOST_PREFIX)
        .is_some_and(|rest| !rest.contains('/'));
    let endings: &[&str] = if host_only { &[SEPARATOR] } else { &[SEPARATOR, "$"] };
    endings
        .iter()
        .map(|ending| with_url_filter(&rule, format!("{filter}{ending}")))
        .collect()
}

fn separator_in_the_middle(rule: Value) -> Value {
    match url_filter(&rule).filter(|filter| filter.contains("\\^")) {
        Some(filter) => with_url_filter(&rule, filter.replace("\\^", SEPARATOR)),
        None => rule,
    }
}

fn convert(list_text: String) -> Vec<String> {
    let (separated, rest): (Vec<&str>, Vec<&str>) = list_text
        .lines()
        .filter(|line| !line.contains("#@#"))
        .partition(|line| ends_in_separator(line));
    let rules: Vec<Value> = content_blocking(&rest)
        .into_iter()
        .chain(content_blocking(&separated).into_iter().flat_map(stop_at_separator))
        .map(separator_in_the_middle)
        .collect();
    let (exceptions, blocking): (Vec<Value>, Vec<Value>) = rules
        .into_iter()
        .partition(|rule| rule["action"]["type"] == "ignore-previous-rules");
    blocking
        .chunks(RULES_PER_FILE)
        .map(|chunk| Value::from([chunk, exceptions.as_slice()].concat()).to_string())
        .collect()
}

fn main() {
    let mut args = env::args().skip(1);
    let out_dir = args.next().expect("usage: nada-filters <out-dir> <list>...");
    fs::create_dir_all(&out_dir).expect("output directory is writable");
    for list in args {
        let name = Path::new(&list)
            .file_stem()
            .and_then(|stem| stem.to_str())
            .expect("list path has a file name")
            .to_owned();
        let text = fs::read_to_string(&list).expect("list file is readable");
        for (index, json) in convert(text).into_iter().enumerate() {
            fs::write(Path::new(&out_dir).join(format!("{name}-{index}.json")), json)
                .expect("rule file is writable");
        }
    }
}

#[cfg(test)]
mod tests {
    use super::convert;

    fn blocks(list: &str, url: &str) -> bool {
        convert(list.to_owned()).iter().any(|file| {
            let rules: serde_json::Value = serde_json::from_str(file).unwrap();
            rules.as_array().unwrap().iter().any(|rule| {
                rule["action"]["type"] == "block"
                    && regex::Regex::new(rule["trigger"]["url-filter"].as_str().unwrap())
                        .unwrap()
                        .is_match(url)
            })
        })
    }

    #[test]
    fn a_path_ending_in_a_separator_stops_there_so_google_doodles_under_logos_still_load() {
        let list = "||google.com/log^";
        assert!(blocks(list, "https://www.google.com/log?format=json"));
        assert!(blocks(list, "https://www.google.com/log"));
        assert!(!blocks(list, "https://www.google.com/logos/doodles/2026/holidays.gif"));
    }

    #[test]
    fn a_domain_ending_in_a_separator_does_not_catch_longer_domains_that_start_the_same() {
        let list = "||ads.example.com^";
        assert!(blocks(list, "https://ads.example.com/banner.js"));
        assert!(blocks(list, "https://ads.example.com:8080/banner.js"));
        assert!(!blocks(list, "https://ads.example.community/"));
    }

    #[test]
    fn a_separator_in_the_middle_matches_a_separator_and_not_a_literal_caret() {
        assert!(blocks("||example.com/ad^banner", "https://example.com/ad/banner.png"));
    }

    #[test]
    fn requests_to_an_ad_server_are_blocked_so_ads_never_download() {
        let files = convert("||ads.example.com^".to_owned());
        assert_eq!(files.len(), 1);
        assert!(files[0].contains(r#""type":"block""#));
        assert!(files[0].contains("ads"));
    }

    #[test]
    fn leftover_ad_boxes_are_hidden_so_pages_do_not_show_empty_slots() {
        let files = convert("example.com##.ad-banner".to_owned());
        assert!(files[0].contains(r#""type":"css-display-none""#));
        assert!(files[0].contains(".ad-banner"));
    }

    #[test]
    fn a_site_exception_to_hiding_does_not_hide_that_element_on_every_other_site() {
        let files = convert("yahoo.com##.ads\ngemini.yahoo.com#@#.ads\n".to_owned());
        let rules: serde_json::Value = serde_json::from_str(&files[0]).unwrap();
        let hiding: Vec<_> = rules
            .as_array()
            .unwrap()
            .iter()
            .filter(|rule| rule["action"]["selector"] == ".ads")
            .collect();
        assert_eq!(hiding.len(), 1, "Gmail keeps each email in a .ads box, so a hide-everywhere rule empties them: {hiding:?}");
        assert_eq!(hiding[0]["trigger"]["if-domain"][0], "yahoo.com");
    }

    #[test]
    fn exceptions_reach_every_file_because_webkit_applies_each_file_on_its_own() {
        let mut list: String = (0..super::RULES_PER_FILE + 1)
            .map(|index| format!("||ads{index}.example.com^\n"))
            .collect();
        list.push_str("@@||ads0.example.com^$domain=allowed.example\n");
        let files = convert(list);
        assert_eq!(files.len(), 2);
        assert!(files.iter().all(|file| file.contains("ignore-previous-rules")));
    }

    #[test]
    fn large_lists_are_split_because_webkit_rejects_oversized_rule_files() {
        let list: String = (0..super::RULES_PER_FILE + 1)
            .map(|index| format!("||ads{index}.example.com^\n"))
            .collect();
        assert_eq!(convert(list).len(), 2);
    }
}
