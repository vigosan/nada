public enum BrowserIdentity {
    public static func name(safari version: String?) -> String {
        let parts = (version ?? "").split(separator: ".", omittingEmptySubsequences: false)
        let isVersion = parts.allSatisfy { !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }
        return "Version/\(isVersion ? version ?? "26.0" : "26.0") Safari/605.1.15"
    }
}
