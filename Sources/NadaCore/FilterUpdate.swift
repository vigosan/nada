import Foundation

public struct FilterArchiveError: Error {
    public init() {}
}

public enum FilterUpdate {
    public static let source = URL(string: "https://github.com/vigosan/nada/releases/download/filters/filters.zip")!
    public static let interval: TimeInterval = 24 * 3600

    public static func isDue(lastUpdate: Date?, now: Date) -> Bool {
        guard let lastUpdate else { return true }
        return now.timeIntervalSince(lastUpdate) >= interval
    }

    public static func install(_ archive: URL, into directory: URL) throws {
        let files = FileManager.default
        let parent = directory.deletingLastPathComponent()
        try files.createDirectory(at: parent, withIntermediateDirectories: true)
        let staging = parent.appending(path: "filters-\(UUID().uuidString)")
        defer { try? files.removeItem(at: staging) }
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-x", "-k", archive.path, staging.path]
        ditto.standardError = FileHandle.nullDevice
        try ditto.run()
        ditto.waitUntilExit()
        let rules = (try? files.contentsOfDirectory(at: staging, includingPropertiesForKeys: nil)) ?? []
        guard ditto.terminationStatus == 0, !rules.isEmpty, rules.allSatisfy({ $0.pathExtension == "json" }) else {
            throw FilterArchiveError()
        }
        if files.fileExists(atPath: directory.path) {
            _ = try files.replaceItemAt(directory, withItemAt: staging)
        } else {
            try files.moveItem(at: staging, to: directory)
        }
    }
}
