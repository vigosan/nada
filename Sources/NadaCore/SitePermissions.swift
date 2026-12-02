import Foundation

public enum PermissionDecision: String, Codable, Sendable {
    case allow
    case deny
}

public struct SitePermission: Equatable, Sendable {
    public let origin: String
    public let device: CaptureDevice
    public let decision: PermissionDecision

    public init(origin: String, device: CaptureDevice, decision: PermissionDecision) {
        self.origin = origin
        self.device = device
        self.decision = decision
    }
}

public struct SitePermissions: Codable, Equatable {
    private var decisions: [String: [String: PermissionDecision]] = [:]

    public init() {}

    public static func origin(scheme: String, host: String, port: Int) -> String {
        port == 0 ? "\(scheme)://\(host)" : "\(scheme)://\(host):\(port)"
    }

    public func decision(for origin: String, _ device: CaptureDevice) -> PermissionDecision? {
        let parts = Self.parts(of: device).map { decisions[origin]?[$0.rawValue] }
        if parts.contains(.deny) { return .deny }
        return parts.allSatisfy { $0 == .allow } ? .allow : nil
    }

    public mutating func remember(_ decision: PermissionDecision, for origin: String, _ device: CaptureDevice) {
        for part in Self.parts(of: device) {
            decisions[origin, default: [:]][part.rawValue] = decision
        }
    }

    public mutating func forget(_ origin: String, _ device: CaptureDevice) {
        for part in Self.parts(of: device) {
            decisions[origin]?[part.rawValue] = nil
        }
        if decisions[origin]?.isEmpty == true { decisions[origin] = nil }
    }

    public var all: [SitePermission] {
        decisions.keys.sorted().flatMap { origin in
            [CaptureDevice.camera, .microphone].compactMap { device in
                decisions[origin]?[device.rawValue].map { SitePermission(origin: origin, device: device, decision: $0) }
            }
        }
    }

    private static func parts(of device: CaptureDevice) -> [CaptureDevice] {
        device == .cameraAndMicrophone ? [.camera, .microphone] : [device]
    }
}
