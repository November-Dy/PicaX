import SwiftUI
#if os(iOS)
import UIKit
#endif

struct ReaderControlsToolbar: ViewModifier {
    let isVisible: Bool
    let isAutoPaging: Bool
    let showsReadingList: Bool
    let allowsVerticalToolbar: Bool
    let canMovePreviousBook: Bool
    let canLoadPreviousChapter: Bool
    let canLoadNextChapter: Bool
    let canMoveNextBook: Bool
    let onToggleAutoPaging: () -> Void
    let onShowChapters: () -> Void
    let onShowReadingList: () -> Void
    let onMovePreviousBook: () -> Void
    let onLoadPreviousChapter: () -> Void
    let onLoadNextChapter: () -> Void
    let onMoveNextBook: () -> Void
    @State private var windowBottomInset: CGFloat = 0
    @State private var diagnosticsText = "阅读器布局诊断中…"

    @ViewBuilder
    func body(content: Content) -> some View {
        // Toolbar visibility priorities require the SDK bundled with Xcode 27.
        #if os(iOS)
        let base = content
            .background(ReaderLayoutDiagnostics(text: $diagnosticsText))
            .overlay(alignment: .topLeading) {
                Text(diagnosticsText)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.yellow)
                    .padding(6)
                    .background(.black.opacity(0.75))
                    .padding(.leading, 6)
                    .padding(.top, 100)
                    .allowsHitTesting(false)
            }
        #endif
        #if os(iOS) && compiler(>=6.4)
        if #available(iOS 27.0, *), allowsVerticalToolbar {
            base
                .toolbar {
                    allControls.visibilityPriority(.high)
                }
                .picaxToolbarVerticalCompressionBehavior(.prefersToolbarItems)
                .picaxToolbarVerticalBehavior(allowsVerticalBar: true)
        } else {
            bottomReaderControls(content: base)
        }
        #elseif os(iOS)
        bottomReaderControls(content: base)
        #else
        content.toolbar {
            allControls
        }
        #endif
    }

    #if os(iOS)
    private func bottomReaderControls<Content: View>(content: Content) -> some View {
        let controlsHeight: CGFloat = 50
        let contentBottomInset = windowBottomInset + (isVisible ? controlsHeight : 0)
        return content
            .background(ReaderWindowBottomInsetBridge(bottomInset: $windowBottomInset))
            .modifier(ReaderBottomBarHider())
            .padding(.bottom, contentBottomInset)
            .ignoresSafeArea(edges: .bottom)
            .overlay(alignment: .bottom) {
                if isVisible {
                    bottomControls(bottomInset: windowBottomInset)
                }
            }
    }
    #endif


    private var allControls: some ToolbarContent {
        ToolbarItemGroup(placement: controlsPlacement) {
            if isVisible {
                readingButtons
                chapterButtons
            }
        }
    }

    @ViewBuilder
    private var readingButtons: some View {
        Button(action: onToggleAutoPaging) {
            Label(
                isAutoPaging ? "停止自动翻页" : "自动翻页",
                systemImage: isAutoPaging ? "timer.circle.fill" : "timer"
            )
        }

        Button(action: onShowChapters) {
            Label("章节", systemImage: "list.bullet")
        }

        if showsReadingList {
            Button(action: onShowReadingList) {
                Label("阅读列表", systemImage: "list.bullet.rectangle")
            }
        }
    }

    @ViewBuilder
    private var chapterButtons: some View {
        if showsReadingList {
            Button(action: onMovePreviousBook) {
                Label("上一本", systemImage: "backward.end")
            }
            .disabled(!canMovePreviousBook)
        }

        Button(action: onLoadPreviousChapter) {
            Label("上一章", systemImage: "chevron.up")
        }
        .disabled(!canLoadPreviousChapter)

        Button(action: onLoadNextChapter) {
            Label("下一章", systemImage: "chevron.down")
        }
        .disabled(!canLoadNextChapter)

        if showsReadingList {
            Button(action: onMoveNextBook) {
                Label("下一本", systemImage: "forward.end")
            }
            .disabled(!canMoveNextBook)
        }
    }

    private var controlsPlacement: ToolbarItemPlacement {
        #if os(macOS)
        .automatic
        #else
        .bottomBar
        #endif
    }

    private func bottomControls(bottomInset: CGFloat) -> some View {
        HStack(spacing: 8) {
            readingButtons
            Spacer(minLength: 0)
            chapterButtons
        }
        .labelStyle(.iconOnly)
        .buttonStyle(ReaderBottomControlButtonStyle())
        .font(.system(size: 20))
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 6 + bottomInset)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.78))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(.white.opacity(0.14))
                .frame(height: 0.5)
        }
    }
}

private struct ReaderBottomControlButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: 32, minHeight: 38)
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.55 : 1) : 0.35)
    }
}

private struct ReaderBottomBarHider: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.toolbar(.hidden, for: .bottomBar)
        } else {
            content
        }
    }
}

#if os(iOS)
private struct ReaderWindowBottomInsetBridge: UIViewControllerRepresentable {
    @Binding var bottomInset: CGFloat

    func makeUIViewController(context: Context) -> Controller {
        Controller(bottomInset: $bottomInset)
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.bottomInset = $bottomInset
        controller.publishBottomInset()
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: Void) {
        controller.restoreBottomSafeArea()
    }

    final class Controller: UIViewController {
        var bottomInset: Binding<CGFloat>

        init(bottomInset: Binding<CGFloat>) {
            self.bottomInset = bottomInset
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
            publishBottomInset()
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            publishBottomInset()
        }

        override func viewSafeAreaInsetsDidChange() {
            super.viewSafeAreaInsetsDidChange()
            publishBottomInset()
        }

        func publishBottomInset() {
            // A window can initially include a hidden tab bar, while iPad tab bars
            // may live at the top or in a sidebar. Prefer the smaller positive inset.
            let tabBarInset = tabBarController?.tabBar.safeAreaInsets.bottom ?? 0
            let windowInset = view.window?.safeAreaInsets.bottom ?? 0
            reconcileHiddenTabBarInset(windowInset: windowInset)
            let value: CGFloat
            if tabBarInset > 0, windowInset > 0 {
                value = min(tabBarInset, windowInset)
            } else {
                value = max(tabBarInset, windowInset)
            }
            guard abs(bottomInset.wrappedValue - value) > 0.5 else { return }
            DispatchQueue.main.async {
                self.bottomInset.wrappedValue = value
            }
        private func reconcileHiddenTabBarInset(windowInset: CGFloat) {
            guard let top = navigationController?.topViewController else { return }
            let currentAdditionalInset = top.additionalSafeAreaInsets.bottom
            let baseInset = top.view.safeAreaInsets.bottom - currentAdditionalInset
            let hiddenTabBarContribution = max(baseInset - windowInset, 0)
            let desiredAdditionalInset = -hiddenTabBarContribution
            if abs(currentAdditionalInset - desiredAdditionalInset) > 0.5 {
                top.additionalSafeAreaInsets.bottom = desiredAdditionalInset
            }
        }

        func restoreBottomSafeArea() {
            navigationController?.topViewController?.additionalSafeAreaInsets.bottom = 0
        }
    }
}
