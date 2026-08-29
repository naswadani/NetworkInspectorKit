#if DEBUG
import SwiftUI
import UniformTypeIdentifiers

public struct InspectorView: View {
    private enum StatusFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case success = "2xx–3xx"
        case failure = "4xx–5xx"
        case pending = "Pending"
        var id: Self { self }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var events: [NetworkEvent] = []
    @State private var query = ""
    @State private var statusFilter = StatusFilter.all
    @State private var exportDocument: InspectorExportDocument?
    @State private var exportType: UTType = .json
    @State private var exportFilename = "network-session.json"
    @State private var isExporting = false

    public init() {}

    public var body: some View {
        NavigationView {
            List(filteredEvents) { event in
                NavigationLink(destination: EventDetailView(event: event)) {
                    EventRow(event: event)
                }
            }
            .overlay {
                if filteredEvents.isEmpty {
                    Text(events.isEmpty ? "No network requests yet" : "No matching requests")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Network Inspector")
            .searchable(text: $query, prompt: "Endpoint or status")
            .safeAreaInset(edge: .top) {
                Picker("Status", selection: $statusFilter) {
                    ForEach(StatusFilter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .background(.regularMaterial)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Menu("Export") {
                        Button("HAR") { prepareExport(format: .har) }
                        Button("JSON") { prepareExport(format: .json) }
                    }
                    Button("Clear") { Task { await NetworkInspector.store.removeAll() } }
                }
            }
        }
        .task {
            let updates = await NetworkInspector.store.updates()
            for await update in updates {
                events = update.sorted { $0.startedAt > $1.startedAt }
            }
        }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: exportType,
            defaultFilename: exportFilename
        ) { _ in }
    }

    private var filteredEvents: [NetworkEvent] {
        events.filter { event in
            let statusMatches: Bool
            switch statusFilter {
            case .all: statusMatches = true
            case .success: statusMatches = (200...399).contains(event.statusCode ?? -1)
            case .failure: statusMatches = (400...599).contains(event.statusCode ?? -1)
            case .pending: statusMatches = event.completedAt == nil
            }
            guard statusMatches else { return false }
            guard !query.isEmpty else { return true }
            return event.url.absoluteString.localizedCaseInsensitiveContains(query)
                || event.method.localizedCaseInsensitiveContains(query)
                || event.statusCode.map(String.init)?.contains(query) == true
        }
    }

    private enum ExportFormat { case har, json }

    private func prepareExport(format: ExportFormat) {
        let data: Data?
        switch format {
        case .har:
            data = try? SessionExporter.har(events: events.reversed())
            exportType = UTType(filenameExtension: "har") ?? .json
            exportFilename = "network-session.har"
        case .json:
            data = try? SessionExporter.json(events: events.reversed())
            exportType = .json
            exportFilename = "network-session.json"
        }
        guard let data else { return }
        exportDocument = InspectorExportDocument(data: data)
        isExporting = true
    }
}

private struct InspectorExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, UTType.data] }
    let data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private struct EventRow: View {
    let event: NetworkEvent

    var body: some View {
        HStack(spacing: 10) {
            Text(event.method)
                .font(.caption.bold())
                .frame(width: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(event.url.path.isEmpty ? "/" : event.url.path)
                    .lineLimit(1)
                Text(event.url.host ?? event.url.absoluteString)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(event.statusCode.map(String.init) ?? "…")
                    .foregroundStyle(statusColor)
                Text(event.latency.map { String(format: "%.0f ms", $0 * 1_000) } ?? "pending")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var statusColor: Color {
        guard let status = event.statusCode else { return .secondary }
        return status >= 400 ? .red : (status >= 200 ? .green : .orange)
    }
}
#endif
