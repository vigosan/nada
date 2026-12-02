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

public enum CapturePrompt {
    public struct Outcome: Equatable, Sendable {
        public let decision: PermissionDecision
        public let remember: Bool

        public init(decision: PermissionDecision, remember: Bool) {
            self.decision = decision
            self.remember = remember
        }
    }

    public static func buttons(embedded: Bool) -> [Text] {
        embedded ? [Strings.allowThisTime, Strings.dontAllow] : [Strings.allowThisTime, Strings.allow, Strings.dontAllow]
    }

    public static func outcome(button: Int?, embedded: Bool) -> Outcome {
        switch (button, embedded) {
        case (0, _): Outcome(decision: .allow, remember: false)
        case (1, false): Outcome(decision: .allow, remember: true)
        case (2, false): Outcome(decision: .deny, remember: true)
        default: Outcome(decision: .deny, remember: false)
        }
    }
}
