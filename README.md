# NetworkInspectorKit

`NetworkInspectorKit` is a DEBUG-only, in-app network inspector for Swift apps. It captures REST and GraphQL requests made by an instrumented `URLSession`, keeps a bounded in-memory timeline, redacts secrets before storage, and exports sanitized HAR or JSON without a proxy or backend.

[![CI](https://github.com/naswadani/NetworkInspectorKit/actions/workflows/ci.yml/badge.svg)](https://github.com/naswadani/NetworkInspectorKit/actions/workflows/ci.yml)

Licensed under the [MIT License](LICENSE).

## Requirements

- iOS 15+
- Swift 5.9+
- No third-party dependencies

## Install with Swift Package Manager

In Xcode, choose **File → Add Package Dependencies…** and enter:

```text
https://github.com/naswadani/NetworkInspectorKit.git
```

Add the `NetworkInspectorKit` product to the app's Debug configuration. The library's public implementation is conditionally compiled under `#if DEBUG`, so the Release module contains no inspector symbols.

Always conditionally import it in the consumer:

```swift
#if DEBUG
import NetworkInspectorKit
#endif
```

## Integrate

Instrument the `URLSessionConfiguration` used by the app's networking layer:

```swift
let configuration: URLSessionConfiguration

#if DEBUG
configuration = NetworkInspector.instrumented(.default)
#else
configuration = .default
#endif

let session = URLSession(configuration: configuration)
```

For dependency-injected networking, use this configuration at the composition root so REST and GraphQL clients share the same instrumented session. `startGlobalInterception()` is also available for legacy sessions, but an explicit configuration is more deterministic.

Wrap the root SwiftUI view to enable the UI trigger:

```swift
var body: some Scene {
    WindowGroup {
        #if DEBUG
        InspectorContainer { RootView() }
        #else
        RootView()
        #endif
    }
}
```

Shake is the default trigger. A floating button can be selected during app startup:

```swift
#if DEBUG
NetworkInspector.configure(
    InspectorConfiguration(
        trigger: .floatingButton,
        additionalSensitiveKeys: ["customer-id", "account-number"]
    )
)
#endif
```

Built-in secret keys—including Authorization, cookies, API keys, tokens, passwords, secrets, PIN, and CVV—are always active and cannot be removed through configuration. URL query items, headers, JSON fields, and form-encoded bodies are matched case-insensitively. Captured data is sanitized before entering the event store; cURL and session exports therefore use redacted values.

The store retains at most 200 events or approximately 20 MiB, whichever limit is reached first. Oldest events are evicted. A response body larger than 20 MiB is never accumulated, and oversized request/response bodies are represented as discarded.

## Inspector features

- Live request timeline with method, endpoint, status, and latency
- Endpoint/status search and segmented status filters
- Headers, query parameters, and pretty-printed JSON body detail
- Redacted “Copy request as cURL”
- Sanitized HAR 1.2 and JSON file export
- Actor-isolated, in-memory event store

Replay/edit and duplicate/slow-request diagnostics are intentionally reserved for the next phase. `slowRequestThreshold` is already part of configuration so that phase can be introduced without changing integration code.

## Example and tests

Open [`ExampleApp/NetworkInspectorExampleApp.xcodeproj`](ExampleApp/NetworkInspectorExampleApp.xcodeproj) in Xcode, select the `NetworkInspectorExampleApp` scheme, choose an iPhone simulator, and run the **Debug** configuration. The app resolves `NetworkInspectorKit` from the parent directory as a local Swift package, so no package URL setup is required.

The floating network button is enabled in the demo for convenience. Run any of these scenarios, then tap that button to inspect the resulting traffic:

- GET with a sensitive query token and custom customer header
- Payment-style POST with Authorization, Cookie, account number, and CVV
- GraphQL-style POST with `operationName`, variables, and access token
- HTTP 401 and HTTP 500 responses
- Two-second delayed response
- Six concurrent requests to exercise actor isolation and live updates

All secret values are fake. Use the detail, cURL, HAR, and JSON features to verify that none of them survive redaction. The demo's Release configuration renders a small confirmation screen and never references an inspector symbol.

The Xcode project is generated from [`ExampleApp/project.yml`](ExampleApp/project.yml) using XcodeGen. Regenerate it after changing project settings with `xcodegen generate` from the `ExampleApp` directory.

Run tests from Xcode or with:

```bash
swift test
```

The tests cover mandatory redaction behavior, HAR structure, count eviction, byte eviction, and oversized-body discard.
