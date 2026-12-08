import SwiftUI
#if os(iOS)
import UIKit
#endif

extension View {
    @ViewBuilder
    func picaxBackgroundPrivacyProtection() -> some View {
        #if os(iOS)
        modifier(BackgroundPrivacyModifier())
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct BackgroundPrivacyModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.background(BackgroundPrivacyBridge(isPresented: scenePhase != .active))
    }
}

/// Attaches privacy effects to existing windows without changing layout or key-window state.
private struct BackgroundPrivacyBridge: UIViewRepresentable {
    let isPresented: Bool

    func makeUIView(context: Context) -> AnchorView { AnchorView() }
    func updateUIView(_ view: AnchorView, context: Context) { view.setPresented(isPresented) }
    static func dismantleUIView(_ view: AnchorView, coordinator: Void) { view.tearDown() }

    final class AnchorView: UIView {
        private var isPresented = false
        private var blurViews: [ObjectIdentifier: UIVisualEffectView] = [:]

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            updatePrivacyViews()
        }

        func setPresented(_ presented: Bool) {
            isPresented = presented
            updatePrivacyViews()
        }

        func tearDown() {
            removePrivacyViews()
        }

        private func updatePrivacyViews() {
            guard isPresented, let scene = window?.windowScene else {
                removePrivacyViews()
                return
            }
            for appWindow in scene.windows where appWindow.windowLevel == .normal {
                let id = ObjectIdentifier(appWindow)
                guard blurViews[id] == nil else { continue }
                let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThickMaterial))
                blurView.frame = appWindow.bounds
                blurView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                blurView.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.35)
                blurView.accessibilityLabel = "隐私保护"
                blurView.accessibilityViewIsModal = true
                appWindow.addSubview(blurView)
                blurViews[id] = blurView
            }
        }

        private func removePrivacyViews() {
            for blurView in blurViews.values {
                blurView.removeFromSuperview()
            }
            blurViews.removeAll()
        }
    }
}
#endif
