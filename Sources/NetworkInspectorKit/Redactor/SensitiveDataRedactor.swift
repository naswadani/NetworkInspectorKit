#if DEBUG
import Foundation

public struct SensitiveDataRedactor: Sendable {
    public static let replacement = "<redacted>"

    private static let protectedKeys: Set<String> = [
        "authorization", "proxy-authorization", "cookie", "set-cookie",
        "x-api-key", "api-key", "apikey", "token", "access-token",
        "access_token", "refresh-token", "refresh_token", "id-token",
        "id_token", "password", "passcode", "pin", "secret",
        "client-secret", "client_secret", "cvv", "otp", "pan",
        "card-number", "card_number", "account-number", "account_number"
    ]

    private let sensitiveKeys: Set<String>

    public init(additionalSensitiveKeys: Set<String> = []) {
        sensitiveKeys = Self.protectedKeys.union(additionalSensitiveKeys.map(Self.normalize))
    }

    public func redact(headers: [String: String]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: headers.map { key, value in
            (key, isSensitive(key) ? Self.replacement : value)
        })
    }

    public func redact(url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems else { return url }
        components.queryItems = queryItems.map { item in
            URLQueryItem(name: item.name, value: isSensitive(item.name) ? Self.replacement : item.value)
        }
        return components.url ?? url
    }

    public func redact(body: Data?, contentType: String? = nil) -> Data? {
        guard let body, !body.isEmpty else { return body }

        if let json = try? JSONSerialization.jsonObject(with: body),
           JSONSerialization.isValidJSONObject(json),
           let redacted = try? JSONSerialization.data(
                withJSONObject: redactJSONObject(json),
                options: [.sortedKeys]
           ) {
            return redacted
        }

        if contentType?.localizedCaseInsensitiveContains("application/x-www-form-urlencoded") == true,
           let text = String(data: body, encoding: .utf8) {
            var components = URLComponents()
            components.query = text
            components.queryItems = components.queryItems?.map { item in
                URLQueryItem(name: item.name, value: isSensitive(item.name) ? Self.replacement : item.value)
            }
            return components.percentEncodedQuery?.data(using: .utf8)
        }

        return body
    }

    public func redact(event: NetworkEvent) -> NetworkEvent {
        var event = event
        event.url = redact(url: event.url)
        event.requestHeaders = redact(headers: event.requestHeaders)
        event.requestBody = redact(
            body: event.requestBody,
            contentType: contentType(in: event.requestHeaders)
        )
        if var response = event.response {
            response.headers = redact(headers: response.headers)
            response.body = redact(body: response.body, contentType: response.mimeType)
            event.response = response
        }
        return event
    }

    private func redactJSONObject(_ object: Any) -> Any {
        if let dictionary = object as? [String: Any] {
            return dictionary.mapValues { value in
                // `mapValues` has no access to the key, so this is handled below.
                redactJSONObject(value)
            }.reduce(into: [String: Any]()) { result, pair in
                result[pair.key] = isSensitive(pair.key) ? Self.replacement : pair.value
            }
        }
        if let array = object as? [Any] {
            return array.map(redactJSONObject)
        }
        return object
    }

    private func contentType(in headers: [String: String]) -> String? {
        headers.first { Self.normalize($0.key) == "content-type" }?.value
    }

    private func isSensitive(_ key: String) -> Bool {
        let normalized = Self.normalize(key)
        return sensitiveKeys.contains(normalized)
            || normalized.hasSuffix("token")
            || normalized.hasSuffix("password")
            || normalized.hasSuffix("secret")
    }

    private static func normalize(_ key: String) -> String {
        key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
#endif
