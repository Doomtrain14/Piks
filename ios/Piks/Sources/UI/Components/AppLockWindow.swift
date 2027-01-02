import SwiftUI
import UIKit

/// Shows the lock screen in a window of its own, above everything else. Inside the app's own window an open sheet,
/// such as Settings, would stay in front of it and could still be used.
struct AppLockWindow<Content: View>: UIViewRepresentable {
    let isShown: Bool
    let style: UIUserInterfaceStyle
    @ViewBuilder let content: Content

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> AnchorView {
        let anchor = AnchorView()
        anchor.isUserInteractionEnabled = false
        anchor.onMove = { [coordinator = context.coordinator] scene in
            coordinator.scene = scene
            coordinator.refresh()
        }
        return anchor
    }

    func updateUIView(_ anchor: AnchorView, context: Context) {
        context.coordinator.isShown = isShown
        context.coordinator.style = style
        context.coordinator.content = AnyView(content)
        context.coordinator.refresh()
    }

    static func dismantleUIView(_ anchor: AnchorView, coordinator: Coordinator) {
        coordinator.isShown = false
        coordinator.refresh()
    }

    /// Knows which screen the app is on, also with several windows on an iPad.
    final class AnchorView: UIView {
        var onMove: ((UIWindowScene?) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            onMove?(window?.windowScene)
        }
    }

    @MainActor
    final class Coordinator {
        weak var scene: UIWindowScene?
        var isShown = false
        var style = UIUserInterfaceStyle.unspecified
        var content = AnyView(EmptyView())

        private var window: UIWindow?
        private weak var coveredWindow: UIWindow?

        func refresh() {
            guard isShown else {
                hide()
                return
            }
            if let host = window?.rootViewController as? UIHostingController<AnyView> {
                host.rootView = content
            } else {
                show()
            }
            window?.overrideUserInterfaceStyle = style
        }

        private func show() {
            guard let scene else { return }
            coveredWindow = scene.keyWindow
            // The keyboard has a window of its own as well, in front of this one
            scene.windows.forEach { $0.endEditing(true) }

            let host = UIHostingController(rootView: content)
            host.view.backgroundColor = .clear
            host.view.accessibilityViewIsModal = true
            let window = UIWindow(windowScene: scene)
            window.windowLevel = .alert + 1
            window.rootViewController = host
            window.makeKeyAndVisible()
            self.window = window
        }

        private func hide() {
            guard let window else { return }
            window.isHidden = true
            window.windowScene = nil
            self.window = nil
            coveredWindow?.makeKey()
        }
    }
}
