#if DEBUG
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct EventDetailView: View {
    let event: NetworkEvent
    @State private var copied = false

    var body: some View {
        List {
            Section("Overview") {
                KeyValueRow(name: "Method", value: event.method)
                KeyValueRow(name: "URL", value: event.url.absoluteString)
                KeyValueRow(name: "Status", value: event.statusCode.map(String.init) ?? "Pending")
                KeyValueRow(name: "Latency", value: event.latency.map { String(format: "%.0f ms", $0 * 1_000) } ?? "Pending")
                if let error = event.errorDescription {
                    KeyValueRow(name: "Error", value: error)
                }
            }

            keyValueSection("Query Parameters", values: NetworkParser.queryParameters(for: event.url))
            keyValueSection("Request Headers", values: sorted(event.requestHeaders))
            bodySection("Request Body", data: event.requestBody, discarded: event.requestBodyWasDiscarded)

            if let response = event.response {
                keyValueSection("Response Headers", values: sorted(response.headers))
                bodySection("Response Body", data: response.body, discarded: event.responseBodyWasDiscarded)
            }

            Section {
                Button(copied ? "Copied" : "Copy request as cURL") {
                    copy(CurlExporter.command(for: event))
                    copied = true
                }
            }
        }
        .navigationTitle(event.url.lastPathComponent.isEmpty ? "Request" : event.url.lastPathComponent)
    }

    @ViewBuilder
    private func keyValueSection(_ title: String, values: [(name: String, value: String)]) -> some View {
        if !values.isEmpty {
            Section(title) {
                ForEach(Array(values.enumerated()), id: \.offset) { _, pair in
                    KeyValueRow(name: pair.name, value: pair.value)
                }
            }
        }
    }

    private func sorted(_ values: [String: String]) -> [(name: String, value: String)] {
        values.sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
            .map { ($0.key, $0.value) }
    }

    @ViewBuilder
    private func bodySection(_ title: String, data: Data?, discarded: Bool) -> some View {
        if data != nil || discarded {
            Section(title) {
                if discarded {
                    Label("Body discarded because it exceeded the memory cap.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                } else {
                    Text(NetworkParser.bodyText(data))
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                }
            }
        }
    }

    private func copy(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}

private struct KeyValueRow: View {
    let name: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(name)
            Spacer(minLength: 16)
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}
#endif
