import Foundation

public enum LocalFile {
    public static func data(at url: URL) throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile, CocoaError.fileNoSuchFile {
            return nil
        }
    }

    public static func text(at url: URL) throws -> String? {
        guard let data = try data(at: url) else { return nil }
        guard let text = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadInapplicableStringEncoding, userInfo: [NSURLErrorKey: url])
        }
        return text
    }

    public static func decode<Value: Decodable>(_ type: Value.Type, at url: URL) throws -> Value? {
        try data(at: url).map { try JSONDecoder().decode(type, from: $0) }
    }

    public static func contents(of folder: URL, options: FileManager.DirectoryEnumerationOptions = []) throws -> [URL] {
        do {
            return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: options)
        } catch CocoaError.fileReadNoSuchFile, CocoaError.fileNoSuchFile {
            return []
        }
    }
}
