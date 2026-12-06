import SwiftUI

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
        if #available(iOS 27.0, *) {
            base
                .toolbar {
                    readingControls
                    chapterControls.visibilityPriority(.high)
                }
                .picaxToolbarVerticalCompressionBehavior(.prefersToolbarItems)
                .picaxToolbarVerticalBehavior(allowsVerticalBar: allowsVerticalToolbar)
        } else {
            base.toolbar {
                readingControls
                chapterControls
            }
        }
        #elseif os(iOS)
        base.toolbar {
            readingControls
            chapterControls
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
                Button(action: onToggleAutoPaging) {
                    Label(
                        isAutoPaging ? "停止自动翻页" : "自动翻页",
                        systemImage: isAutoPaging ? "timer.circle.fill" : "timer"
                    )
                }
                .help(isAutoPaging ? "停止自动翻页 (Space)" : "开始自动翻页 (Space)")

                Button(action: onShowChapters) {
                    Label("章节", systemImage: "list.bullet")
                }
                .help("章节目录 (⇧⌘C)")

                if showsReadingList {
                    Button(action: onShowReadingList) {
                        Label("阅读列表", systemImage: "list.bullet.rectangle")
                    }
                    .help("阅读列表")
                }
            }
        }
    }

    private var chapterControls: some ToolbarContent {
        ToolbarItemGroup(placement: controlsPlacement) {
            if isVisible {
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
                .help("上一章 ([)")

                Button(action: onLoadNextChapter) {
                    Label("下一章", systemImage: "chevron.down")
                }
                .disabled(!canLoadNextChapter)
                .help("下一章 (])")

                if showsReadingList {
                    Button(action: onMoveNextBook) {
                        Label("下一本", systemImage: "forward.end")
                    }
                    .disabled(!canMoveNextBook)
                }
            }
        }
    }

    private var controlsPlacement: ToolbarItemPlacement {
        #if os(macOS) || os(visionOS)
        .automatic
        #else
        .bottomBar
        #endif
    }
}
