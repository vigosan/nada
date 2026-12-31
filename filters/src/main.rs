use adblock::lists::{FilterSet, ParseOptions};
use serde_json::{Value, json};
use std::{collections::HashMap, env, fs, path::Path};

const RULES_PER_FILE: usize = 40_000;
const SEPARATOR: &str = "[^a-zA-Z0-9_.%-]";
const HOST_PREFIX: &str = "^[^:]+:(//)?([^/]+\\.)?";
const ENTITY_ENDINGS: [&str; 16] = [
    "com", "es", "co.uk", "de", "fr", "it", "nl", "pl", "pt", "be", "at", "ch", "ca", "com.au", "com.br", "com.mx",
];
const NOTICES_THAT_LOCK_THE_PAGE: [&str; 1] = ["fides-"];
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

fn hosts(domain: &str) -> Vec<String> {
    match domain.strip_suffix(".*") {
        Some(name) => ENTITY_ENDINGS.iter().map(|ending| format!("{name}.{ending}")).collect(),
        None => vec![domain.to_owned()],
    }
}

fn is_within(host: &str, parent: &str) -> bool {
    host.strip_suffix(parent)
        .is_some_and(|rest| rest.is_empty() || rest.ends_with('.'))
}

#[derive(Default)]
struct HidingExceptions {
    by_selector: HashMap<String, Vec<String>>,
    generic: Vec<String>,
    all: Vec<String>,
}

impl HidingExceptions {
    fn read(lists: &str) -> Self {
        let mut exceptions = Self::default();
        for line in lists.lines().map(str::trim).filter(|line| !line.starts_with('!')) {
            if let Some((domains, selector)) = line.split_once("#@#") {
                let domains = domains.split(',').filter(|domain| !domain.is_empty() && !domain.starts_with('~'));
                exceptions.by_selector.entry(selector.to_owned()).or_default().extend(domains.flat_map(hosts));
            } else if let Some((pattern, options)) = line.strip_prefix("@@").and_then(|rule| rule.rsplit_once('$')) {
                let options: Vec<&str> = options.split(',').collect();
                let sites = if options.iter().any(|option| ["elemhide", "ehide"].contains(option)) {
                    &mut exceptions.all
                } else if options.iter().any(|option| ["generichide", "ghide"].contains(option)) {
                    &mut exceptions.generic
                } else {
                    continue;
                };
                match options.iter().find_map(|option| option.strip_prefix("domain=")) {
                    Some(domains) => sites.extend(domains.split('|').filter(|domain| !domain.starts_with('~')).flat_map(hosts)),
                    None => sites.extend(Self::site(pattern)),
                }
            }
        }
        exceptions
    }

    fn site(pattern: &str) -> Vec<String> {
        let Some(rest) = pattern.strip_prefix("||").or_else(|| pattern.split_once("://").map(|(_, rest)| rest)) else {
            return vec![];
        };
        let host = rest.split(['/', '^', '?', ':']).next().unwrap_or_default();
        match host.strip_suffix('.') {
            Some(name) => hosts(&format!("{name}.*")),
            None => hosts(host),
        }
    }

    fn apply(&self, mut rule: Value) -> Option<Value> {
        let none = vec![];
        let selector = rule["action"]["selector"].as_str().unwrap_or_default();
        if NOTICES_THAT_LOCK_THE_PAGE.iter().any(|notice| selector.contains(notice)) {
            return None;
        }
        let excepted = self.by_selector.get(selector).unwrap_or(&none);
        if let Some(domains) = strings(&rule["trigger"]["if-domain"]) {
            let kept: Vec<String> = domains
                .iter()
                .filter(|domain| !excepted.iter().any(|exception| is_within(domain, exception)))
                .flat_map(|domain| {
                    if excepted.iter().any(|exception| is_within(exception, domain)) {
                        vec![domain.clone(), format!("www.{domain}")]
                    } else {
                        vec![format!("*{domain}")]
                    }
                })
                .collect();
            if kept.is_empty() {
                return None;
            }
            rule["trigger"]["if-domain"] = Value::from(kept);
            return Some(rule);
        }
        let mut unless: Vec<String> = strings(&rule["trigger"]["unless-domain"])
            .unwrap_or_default()
            .iter()
            .chain(excepted)
            .map(|domain| format!("*{domain}"))
            .collect();
        unless.sort();
        unless.dedup();
        if !unless.is_empty() {
            rule["trigger"]["unless-domain"] = Value::from(unless);
        }
        Some(rule)
    }
}

fn strings(value: &Value) -> Option<Vec<String>> {
    value.as_array().map(|values| values.iter().filter_map(Value::as_str).map(str::to_owned).collect())
}

fn show_everything_on(sites: &[String]) -> Option<Value> {
    let domains: Vec<String> = sites.iter().map(|site| format!("*{site}")).collect();
    (!domains.is_empty()).then(|| {
        json!({
            "action": { "type": "ignore-previous-rules" },
            "trigger": { "url-filter": ".*", "resource-type": ["document"], "if-domain": domains },
        })
    })
}

fn keeps_pages_loading(rule: &Value) -> bool {
    let trigger = &rule["trigger"];
    trigger["url-filter"] == ".*"
        && trigger["load-type"] == json!(["first-party"])
        && trigger["resource-type"] == json!(["document"])
        && trigger["if-domain"].is_null()
        && trigger["unless-domain"].is_null()
}

fn is_hiding(rule: &Value) -> bool {
    rule["action"]["type"] == "css-display-none"
}

fn is_for_some_sites(rule: &Value) -> bool {
    !rule["trigger"]["if-domain"].is_null()
}

fn convert(list_text: &str, hiding: &HidingExceptions) -> Vec<String> {
    let (separated, rest): (Vec<&str>, Vec<&str>) = list_text
        .lines()
        .filter(|line| !line.contains("#@#"))
        .partition(|line| ends_in_separator(line));
    let rules: Vec<Value> = content_blocking(&rest)
        .into_iter()
        .chain(content_blocking(&separated).into_iter().flat_map(stop_at_separator))
        .map(separator_in_the_middle)
        .collect();
    let (exceptions, rules): (Vec<Value>, Vec<Value>) = rules
        .into_iter()
        .partition(|rule| rule["action"]["type"] == "ignore-previous-rules");
    let (pages, exceptions): (Vec<Value>, Vec<Value>) = exceptions.into_iter().partition(keeps_pages_loading);
    let pages = &pages[..pages.len().min(1)];
    let (hides, blocks): (Vec<Value>, Vec<Value>) = rules.into_iter().partition(is_hiding);
    let (on_sites, everywhere): (Vec<Value>, Vec<Value>) =
        hides.into_iter().filter_map(|rule| hiding.apply(rule)).partition(is_for_some_sites);
    let no_generic: Vec<Value> = show_everything_on(&hiding.generic).into_iter().collect();
    let no_hiding: Vec<Value> = show_everything_on(&hiding.all).into_iter().collect();
    let ordered: Vec<Value> = [blocks, everywhere, on_sites].concat();
    ordered
        .chunks(RULES_PER_FILE)
        .map(|chunk| {
            let blocks = chunk.partition_point(|rule| !is_hiding(rule));
            let everywhere = chunk.partition_point(|rule| !is_hiding(rule) || !is_for_some_sites(rule));
            Value::from(
                [
                    &chunk[..blocks],
                    pages,
                    &chunk[blocks..everywhere],
                    &no_generic,
                    &chunk[everywhere..],
                    &no_hiding,
                    &exceptions,
                ]
                .concat(),
            )
            .to_string()
        })
        .collect()
}

fn main() {
    let mut args = env::args().skip(1);
    let out_dir = args.next().expect("usage: nada-filters <out-dir> <list>...");
    fs::create_dir_all(&out_dir).expect("output directory is writable");
    let lists: Vec<(String, String)> = args
        .map(|list| {
            let text = fs::read_to_string(&list).expect("list file is readable");
            (list, text)
        })
        .collect();
    let everything: String = lists.iter().map(|(_, text)| format!("{text}\n")).collect();
    let hiding = HidingExceptions::read(&everything);
    for (list, text) in lists {
        let name = Path::new(&list)
            .file_stem()
            .and_then(|stem| stem.to_str())
            .expect("list path has a file name")
            .to_owned();
        for (index, json) in convert(&text, &hiding).into_iter().enumerate() {
            fs::write(Path::new(&out_dir).join(format!("{name}-{index}.json")), json)
                .expect("rule file is writable");
        }
    }
}

#[cfg(test)]
mod tests {
    use super::HidingExceptions;

    fn convert(list: String) -> Vec<String> {
        super::convert(&list, &HidingExceptions::read(&list))
    }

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
        assert!(hiding[0]["trigger"]["unless-domain"].is_null());
    }

    fn domain_matches(domains: &serde_json::Value, host: &str) -> bool {
        domains.as_array().unwrap().iter().any(|domain| {
            let domain = domain.as_str().unwrap();
            match domain.strip_prefix('*') {
                Some(parent) => host == parent || host.ends_with(&format!(".{parent}")),
                None => host == domain,
            }
        })
    }

    fn hides(list: &str, host: &str, selector: &str) -> bool {
        let url = format!("https://{host}/");
        convert(list.to_owned()).iter().any(|file| {
            let rules: serde_json::Value = serde_json::from_str(file).unwrap();
            let mut hidden = false;
            for rule in rules.as_array().unwrap() {
                let trigger = &rule["trigger"];
                let applies = regex::Regex::new(trigger["url-filter"].as_str().unwrap()).unwrap().is_match(&url)
                    && (trigger["if-domain"].is_null() || domain_matches(&trigger["if-domain"], host))
                    && (trigger["unless-domain"].is_null() || !domain_matches(&trigger["unless-domain"], host))
                    && (trigger["resource-type"].is_null()
                        || trigger["resource-type"].as_array().unwrap().iter().any(|kind| kind == "document"));
                match rule["action"]["type"].as_str().unwrap() {
                    _ if !applies => {}
                    "ignore-previous-rules" => hidden = false,
                    "css-display-none" if rule["action"]["selector"] == selector => hidden = true,
                    _ => {}
                }
            }
            hidden
        })
    }

    #[test]
    fn hiding_survives_the_rule_that_keeps_pages_themselves_from_being_blocked() {
        let list = "||ads.example.com^\n##.ad-banner\nshop.com##.promo\n";
        assert!(hides(list, "news.com", ".ad-banner"));
        assert!(hides(list, "shop.com", ".promo"));
        assert!(!hides(list, "news.com", ".promo"));
    }

    #[test]
    fn a_rule_for_a_site_also_hides_on_its_subdomains_because_most_sites_live_under_www() {
        assert!(hides("||a.com^\nshop.com##.promo\n", "www.shop.com", ".promo"));
        assert!(!hides("||a.com^\nshop.com##.promo\n", "workshop.com", ".promo"));
        assert!(!hides("||a.com^\n~shop.com##.promo\n", "www.shop.com", ".promo"));
    }

    #[test]
    fn a_site_where_hiding_breaks_something_is_left_alone_and_the_rest_are_not() {
        let list = "||a.com^\n##.ads\nmail.com#@#.ads\n";
        assert!(!hides(list, "mail.com", ".ads"));
        assert!(!hides(list, "www.mail.com", ".ads"));
        assert!(hides(list, "news.com", ".ads"));
    }

    #[test]
    fn an_exception_for_a_subdomain_does_not_give_the_ads_back_to_the_whole_site() {
        let list = "||a.com^\nyahoo.com##.ads\ngemini.yahoo.com#@#.ads\n";
        assert!(!hides(list, "gemini.yahoo.com", ".ads"));
        assert!(hides(list, "yahoo.com", ".ads"));
        assert!(hides(list, "www.yahoo.com", ".ads"));
    }

    #[test]
    fn an_exception_for_the_whole_site_removes_the_rule_written_for_it() {
        assert!(!hides("||a.com^\nshop.com,news.com##.ads\nshop.com#@#.ads\n", "shop.com", ".ads"));
        assert!(hides("||a.com^\nshop.com,news.com##.ads\nshop.com#@#.ads\n", "news.com", ".ads"));
    }

    #[test]
    fn a_site_that_opts_out_of_generic_hiding_keeps_the_rules_written_for_it() {
        let list = "||a.com^\n##.ads\nshop.com##.promo\n@@||shop.com^$generichide\n";
        assert!(!hides(list, "www.shop.com", ".ads"));
        assert!(hides(list, "www.shop.com", ".promo"));
        assert!(hides(list, "news.com", ".ads"));
    }

    #[test]
    fn a_consent_notice_that_locks_scrolling_stays_so_the_page_can_be_answered_and_read() {
        let list = "||a.com^\nnytimes.com###fides-overlay\n##.fides-overlay\nnytimes.com##.promo\n";
        assert!(!hides(list, "www.nytimes.com", "#fides-overlay"));
        assert!(!hides(list, "news.com", ".fides-overlay"));
        assert!(hides(list, "www.nytimes.com", ".promo"));
    }

    #[test]
    fn a_site_that_opts_out_of_all_hiding_gets_none() {
        let list = "||a.com^\n##.ads\nshop.com##.promo\n@@||shop.com^$elemhide\n";
        assert!(!hides(list, "shop.com", ".ads"));
        assert!(!hides(list, "shop.com", ".promo"));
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
