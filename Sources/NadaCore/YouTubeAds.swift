public enum YouTubeAds {
    public static let prune = #"""
    (() => {
      if (!/(^|\.)youtube(-nocookie)?\.com$/.test(location.hostname)) return;
      const keys = ["adPlacements", "adSlots", "playerAds"];
      const strip = (value) => {
        for (const target of [value, value?.playerResponse]) {
          if (target && typeof target === "object") keys.forEach((key) => delete target[key]);
        }
        return value;
      };
      const parse = JSON.parse;
      JSON.parse = function (...args) { return strip(parse.apply(this, args)); };
      const json = Response.prototype.json;
      Response.prototype.json = function () { return json.call(this).then(strip); };
      let initial;
      Object.defineProperty(window, "ytInitialPlayerResponse", {
        configurable: true,
        get: () => initial,
        set: (value) => { initial = strip(value); },
      });
    })();
    """#
}
