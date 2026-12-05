import SwiftUI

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

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(macOS)
        content.toolbar {
            readingControls
            chapterControls
        }
        #else
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if isVisible {
                bottomControls
            }
        }
        #endif
    }

    private var readingControls: some ToolbarContent {
        ToolbarItemGroup(placement: .automatic) {
            if isVisible {
                readingButtons
            }
        }
    }

    private var chapterControls: some ToolbarContent {
        ToolbarItemGroup(placement: .automatic) {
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

    private var bottomControls: some View {
        HStack(spacing: 8) {
            readingButtons
            Spacer(minLength: 0)
            chapterButtons
        }
        .labelStyle(.iconOnly)
        .buttonStyle(ReaderBottomControlButtonStyle())
        .font(.title3)
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background {
            Color.black.opacity(0.78)
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(.white.opacity(0.14))
                        .frame(height: 0.5)
                }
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
