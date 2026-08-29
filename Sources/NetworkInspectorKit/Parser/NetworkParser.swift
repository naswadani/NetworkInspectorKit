#if DEBUG
import Foundation

public enum NetworkParser {
    public static func prettyPrintedJSON(_ data: Data?) -> String? {
        guard let data,
              let object = try? JSONSerialization.jsonObject(with: data),
              JSONSerialization.isValidJSONObject(object),
              let pretty = try? JSONSerialization.data(
                withJSONObject: object,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
              ) else { return nil }
        return String(data: pretty, encoding: .utf8)
    }

    public static func bodyText(_ data: Data?) -> String {
        guard let data else { return "No body" }
        return prettyPrintedJSON(data)
            ?? String(data: data, encoding: .utf8)
            ?? "<\(data.count) bytes of binary data>"
    }

    public static func queryParameters(for url: URL) -> [(name: String, value: String)] {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.map {
            ($0.name, $0.value ?? "")
        } ?? []
    }

    /// Produces a compact, line-oriented JSON comparison useful in diagnostics.
    public static func diffJSON(_ lhs: Data?, _ rhs: Data?) -> [String] {
        guard let left = prettyPrintedJSON(lhs), let right = prettyPrintedJSON(rhs) else {
            return lhs == rhs ? [] : ["- \(bodyText(lhs))", "+ \(bodyText(rhs))"]
        }
        let leftLines = left.components(separatedBy: .newlines)
        let rightLines = right.components(separatedBy: .newlines)
        let count = max(leftLines.count, rightLines.count)
        return (0..<count).flatMap { index -> [String] in
            let leftLine = index < leftLines.count ? leftLines[index] : nil
            let rightLine = index < rightLines.count ? rightLines[index] : nil
            guard leftLine != rightLine else { return [] }
            return [leftLine.map { "- \($0)" }, rightLine.map { "+ \($0)" }].compactMap { $0 }
        }
    }
}

public enum CurlExporter {
    public static func command(for event: NetworkEvent) -> String {
        let event = SensitiveDataRedactor().redact(event: event)
        var parts = ["curl", "-X", shellQuote(event.method)]
        for (key, value) in event.requestHeaders.sorted(by: { $0.key < $1.key }) {
            parts += ["-H", shellQuote("\(key): \(value)")]
        }
        if let body = event.requestBody, let text = String(data: body, encoding: .utf8) {
            parts += ["--data-raw", shellQuote(text)]
        }
        parts.append(shellQuote(event.url.absoluteString))
        return parts.joined(separator: " ")
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
#endif
