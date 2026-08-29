#if DEBUG
import Foundation

/// The single integration point for installing and presenting the inspector.
public enum NetworkInspector {
    public static let store = NetworkEventStore()

    public static var configuration = InspectorConfiguration()

    /// Updates inspector behavior. Built-in redaction keys cannot be removed.
    public static func configure(_ configuration: InspectorConfiguration) {
        self.configuration = configuration
    }

    /// Returns a copy of a URL session configuration with interception enabled.
    /// Use the returned configuration to construct the app's URLSession.
    public static func instrumented(
        _ configuration: URLSessionConfiguration = .default
    ) -> URLSessionConfiguration {
        let copy = configuration.copy() as? URLSessionConfiguration ?? configuration
        var protocolClasses = copy.protocolClasses ?? []
        if !protocolClasses.contains(where: { $0 == NetworkInterceptorProtocol.self }) {
            protocolClasses.insert(NetworkInterceptorProtocol.self, at: 0)
        }
        copy.protocolClasses = protocolClasses
        return copy
    }

    /// Registers interception for URLSession.shared and sessions created later.
    /// Prefer `instrumented(_:)` for deterministic behavior.
    @discardableResult
    public static func startGlobalInterception() -> Bool {
        URLProtocol.registerClass(NetworkInterceptorProtocol.self)
    }

    public static func stopGlobalInterception() {
        URLProtocol.unregisterClass(NetworkInterceptorProtocol.self)
    }
}

public struct InspectorConfiguration: Sendable {
    public enum Trigger: Sendable {
        case shake
        case floatingButton
    }

    public var trigger: Trigger
    public var additionalSensitiveKeys: Set<String>
    public var slowRequestThreshold: TimeInterval

    public init(
        trigger: Trigger = .shake,
        additionalSensitiveKeys: Set<String> = [],
        slowRequestThreshold: TimeInterval = 1.0
    ) {
        self.trigger = trigger
        self.additionalSensitiveKeys = additionalSensitiveKeys
        self.slowRequestThreshold = max(0, slowRequestThreshold)
    }
}
#endif
