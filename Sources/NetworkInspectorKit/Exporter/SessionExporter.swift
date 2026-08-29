#if DEBUG
import Foundation

public enum SessionExporter {
    public static func json(events: [NetworkEvent]) throws -> Data {
        let events = events.map { SensitiveDataRedactor().redact(event: $0) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(events)
    }

    public static func har(events: [NetworkEvent]) throws -> Data {
        let events = events.map { SensitiveDataRedactor().redact(event: $0) }
        let entries = events.map(harEntry)
        let root: [String: Any] = [
            "log": [
                "version": "1.2",
                "creator": ["name": "NetworkInspectorKit", "version": "1.0.0"],
                "entries": entries
            ]
        ]
        return try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    private static func harEntry(_ event: NetworkEvent) -> [String: Any] {
        let requestBodyText = event.requestBody.flatMap { String(data: $0, encoding: .utf8) }
        let responseBody = event.response?.body
        let responseBodyText = responseBody.flatMap { String(data: $0, encoding: .utf8) }

        var request: [String: Any] = [
            "method": event.method,
            "url": event.url.absoluteString,
            "httpVersion": "HTTP/1.1",
            "headers": harHeaders(event.requestHeaders),
            "cookies": [],
            "queryString": NetworkParser.queryParameters(for: event.url).map {
                ["name": $0.name, "value": $0.value]
            },
            "headersSize": -1,
            "bodySize": event.requestBody?.count ?? 0
        ]
        if let requestBodyText {
            request["postData"] = [
                "mimeType": header(named: "content-type", in: event.requestHeaders) ?? "application/octet-stream",
                "text": requestBodyText
            ]
        }

        var content: [String: Any] = [
            "size": responseBody?.count ?? 0,
            "mimeType": event.response?.mimeType ?? "application/octet-stream"
        ]
        if let responseBodyText { content["text"] = responseBodyText }

        let response: [String: Any] = [
            "status": event.response?.statusCode ?? 0,
            "statusText": HTTPURLResponse.localizedString(forStatusCode: event.response?.statusCode ?? 0),
            "httpVersion": "HTTP/1.1",
            "headers": harHeaders(event.response?.headers ?? [:]),
            "cookies": [],
            "content": content,
            "redirectURL": "",
            "headersSize": -1,
            "bodySize": responseBody?.count ?? 0
        ]

        return [
            "startedDateTime": ISO8601DateFormatter().string(from: event.startedAt),
            "time": (event.latency ?? 0) * 1_000,
            "request": request,
            "response": response,
            "cache": [:],
            "timings": ["send": 0, "wait": (event.latency ?? 0) * 1_000, "receive": 0]
        ]
    }

    private static func harHeaders(_ headers: [String: String]) -> [[String: String]] {
        headers.sorted(by: { $0.key < $1.key }).map { ["name": $0.key, "value": $0.value] }
    }

    private static func header(named name: String, in headers: [String: String]) -> String? {
        headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
    }
}
#endif
