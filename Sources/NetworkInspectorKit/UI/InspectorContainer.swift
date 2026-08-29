#if DEBUG
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

public struct InspectorContainer<Content: View>: View {
    private let content: Content
    @State private var isPresented = false

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .overlay(alignment: .bottomTrailing) {
                if usesFloatingButton {
                    Button {
                        isPresented = true
                    } label: {
                        Image(systemName: "network")
                            .font(.title2)
                            .padding(14)
                            .background(.ultraThinMaterial, in: Circle())
                            .shadow(radius: 4)
                    }
                    .accessibilityLabel("Open network inspector")
                    .padding()
                }
            }
            .background(shakeTrigger)
            .sheet(isPresented: $isPresented) {
                InspectorView()
            }
    }

    private var usesFloatingButton: Bool {
        #if canImport(UIKit)
        return NetworkInspector.configuration.trigger == .floatingButton
        #else
        return true
        #endif
    }

    @ViewBuilder private var shakeTrigger: some View {
        #if canImport(UIKit)
        if NetworkInspector.configuration.trigger == .shake {
            ShakeDetector { isPresented = true }
                .frame(width: 0, height: 0)
        }
        #endif
    }
}

#if canImport(UIKit)
private struct ShakeDetector: UIViewControllerRepresentable {
    let onShake: () -> Void

    func makeUIViewController(context: Context) -> ShakeViewController {
        let controller = ShakeViewController()
        controller.onShake = onShake
        return controller
    }

    func updateUIViewController(_ uiViewController: ShakeViewController, context: Context) {
        uiViewController.onShake = onShake
    }
}

private final class ShakeViewController: UIViewController {
    var onShake: (() -> Void)?
    override var canBecomeFirstResponder: Bool { true }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()
    }

    override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake { onShake?() }
    }
}
#endif
#endif
