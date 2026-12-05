import SwiftUI
#if os(iOS)
import UIKit
#endif

struct ReaderControlsToolbar: ViewModifier {
    let isVisible: Bool
    let isAutoPaging: Bool
    let showsReadingList: Bool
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

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        let controlsHeight: CGFloat = 50
        let contentBottomInset = windowBottomInset + (isVisible ? controlsHeight : 0)
        content
            .background(ReaderWindowBottomInsetBridge(bottomInset: $windowBottomInset))
            .padding(.bottom, contentBottomInset)
            .ignoresSafeArea(edges: .bottom)
            .overlay(alignment: .bottom) {
                if isVisible {
                    bottomControls(bottomInset: windowBottomInset)
                }
            }
        #else
        content.toolbar {
            readingControls
            chapterControls
        }
        #endif
    }

    private var readingControls: some ToolbarContent {
        ToolbarItemGroup(placement: controlsPlacement) {
            if isVisible {
                readingButtons
            }
        }
    }

    private var chapterControls: some ToolbarContent {
        ToolbarItemGroup(placement: controlsPlacement) {
            if isVisible {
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

#if os(iOS)
private struct ReaderWindowBottomInsetBridge: UIViewRepresentable {
    @Binding var bottomInset: CGFloat

    func makeUIView(context: Context) -> AnchorView {
        AnchorView(bottomInset: $bottomInset)
    }

    func updateUIView(_ view: AnchorView, context: Context) {
        view.bottomInset = $bottomInset
        view.publishBottomInset()
    }

    final class AnchorView: UIView {
        var bottomInset: Binding<CGFloat>

        init(bottomInset: Binding<CGFloat>) {
            self.bottomInset = bottomInset
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            publishBottomInset()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            publishBottomInset()
        }

        func publishBottomInset() {
            let value = window?.safeAreaInsets.bottom ?? 0
            guard abs(bottomInset.wrappedValue - value) > 0.5 else { return }
            DispatchQueue.main.async {
                self.bottomInset.wrappedValue = value
            }
        }
    }
}
#endif
