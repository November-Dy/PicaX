#if os(iOS)
import SwiftUI
import UIKit

/// Temporary on-device reader layout diagnostics. Removed after the inset source is identified.
struct ReaderLayoutDiagnostics: UIViewControllerRepresentable {
    @Binding var text: String

    func makeUIViewController(context: Context) -> Controller {
        Controller(text: $text)
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.text = $text
        controller.publish()
    }

    final class Controller: UIViewController {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func loadView() {
            view = UIView()
            view.isHidden = true
            view.isUserInteractionEnabled = false
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            publish()
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            publish()
        }

        override func viewSafeAreaInsetsDidChange() {
            super.viewSafeAreaInsetsDidChange()
            publish()
        }

        func publish() {
            let window = view.window
            let tabs = tabBarController
            let navigation = navigationController
            let top = navigation?.topViewController
            let lines = [
                "W \(size(window?.bounds)) inset \(inset(window?.safeAreaInsets))",
                "T \(size(tabs?.view.bounds)) inset \(inset(tabs?.view.safeAreaInsets)) hidden \(tabs?.tabBar.isHidden.description ?? "-")",
                "N \(size(top?.view.bounds)) inset \(inset(top?.view.safeAreaInsets))",
                "Toolbar \(size(navigation?.toolbar.bounds)) hidden \(navigation?.isToolbarHidden.description ?? "-")"
            ].joined(separator: "\n")
            guard text.wrappedValue != lines else { return }
            DispatchQueue.main.async {
                self.text.wrappedValue = lines
            }
        }

        private func size(_ rect: CGRect?) -> String {
            guard let rect else { return "-" }
            return "\(Int(rect.width))x\(Int(rect.height))@\(Int(rect.minY))"
        }

        private func inset(_ insets: UIEdgeInsets?) -> String {
            guard let insets else { return "-" }
            return "t\(Int(insets.top)) b\(Int(insets.bottom))"
        }
    }
}
#endif
