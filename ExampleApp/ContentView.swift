#if DEBUG
import SwiftUI
import NetworkInspectorKit

struct ContentView: View {
    @State private var results: [DemoCallResult] = []
    @State private var runningScenarioIDs: Set<String> = []

    private let client = DemoAPIClient.shared

    var body: some View {
        NavigationView {
            List {
                Section {
                    Label("Tap a scenario, then open the floating network button.", systemImage: "network")
                        .font(.subheadline)
                    Text("Secrets below are intentionally fake. The inspector and every export should show them as <redacted>.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("REST and GraphQL") {
                    scenarioButton(.restGet)
                    scenarioButton(.paymentPost)
                    scenarioButton(.graphQL)
                }

                Section("Errors and performance") {
                    scenarioButton(.unauthorized)
                    scenarioButton(.serverError)
                    scenarioButton(.slowRequest)
                    burstButton
                }

                Section("Recent app results") {
                    if results.isEmpty {
                        Text("No calls yet")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(results) { result in
                            ResultRow(result: result)
                        }
                    }
                }

                Section("What to verify") {
                    Text("• Authorization, Cookie, token, CVV, and account number are redacted")
                    Text("• Error filters include HTTP 401 and 500")
                    Text("• Slow request takes about two seconds")
                    Text("• Burst creates several concurrent timeline entries")
                    Text("• HAR and JSON exports contain no fake secrets")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .navigationTitle("Inspector Lab")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        results.removeAll()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .disabled(results.isEmpty)
                    .accessibilityLabel("Clear app results")
                }
            }
        }
    }

    @ViewBuilder
    private func scenarioButton(_ scenario: DemoScenario) -> some View {
        Button {
            run(scenario)
        } label: {
            ScenarioRow(
                scenario: scenario,
                isRunning: runningScenarioIDs.contains(scenario.id)
            )
        }
        .buttonStyle(.plain)
        .disabled(runningScenarioIDs.contains(scenario.id))
    }

    private var burstButton: some View {
        Button {
            runBurst()
        } label: {
            ScenarioRow(
                scenario: .concurrentBurst,
                isRunning: runningScenarioIDs.contains(DemoScenario.concurrentBurst.id)
            )
        }
        .buttonStyle(.plain)
        .disabled(runningScenarioIDs.contains(DemoScenario.concurrentBurst.id))
    }

    private func run(_ scenario: DemoScenario) {
        runningScenarioIDs.insert(scenario.id)
        Task {
            let result = await client.perform(scenario)
            await MainActor.run {
                results.insert(result, at: 0)
                runningScenarioIDs.remove(scenario.id)
            }
        }
    }

    private func runBurst() {
        let burst = DemoScenario.concurrentBurst
        runningScenarioIDs.insert(burst.id)
        Task {
            let newResults = await client.performBurst(count: 6)
            await MainActor.run {
                results.insert(contentsOf: newResults, at: 0)
                runningScenarioIDs.remove(burst.id)
            }
        }
    }
}

private struct ScenarioRow: View {
    let scenario: DemoScenario
    let isRunning: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: scenario.systemImage)
                .frame(width: 28)
                .foregroundStyle(scenario.tint)
            VStack(alignment: .leading, spacing: 3) {
                Text(scenario.title)
                    .foregroundStyle(.primary)
                Text(scenario.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if isRunning {
                ProgressView()
            } else {
                Image(systemName: "play.circle")
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}

private struct ResultRow: View {
    let result: DemoCallResult

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: result.succeeded ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(result.succeeded ? .green : .red)
            VStack(alignment: .leading, spacing: 2) {
                Text(result.title)
                    .lineLimit(1)
                Text(result.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Text(String(format: "%.0f ms", result.duration * 1_000))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}
#endif
