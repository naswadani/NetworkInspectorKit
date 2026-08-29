import SwiftUI

#if DEBUG
import NetworkInspectorKit

@main
struct NetworkInspectorExampleApp: App {
    init() {
        NetworkInspector.configure(
            InspectorConfiguration(
                trigger: .floatingButton,
                additionalSensitiveKeys: ["x-customer-id"]
            )
        )
    }

    var body: some Scene {
        WindowGroup {
            InspectorContainer {
                ContentView()
            }
        }
    }
}
#else
@main
struct NetworkInspectorExampleApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 12) {
                Image(systemName: "lock.shield")
                    .font(.largeTitle)
                Text("Release build")
                    .font(.headline)
                Text("NetworkInspectorKit is not compiled into this configuration.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}
#endif
