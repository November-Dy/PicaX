import SwiftUI

extension View {
    @ViewBuilder
    func picaxAppLockProtection() -> some View {
        #if os(iOS)
        modifier(AppLockProtectionModifier())
        #elseif os(macOS)
        modifier(MacOSAppLockProtectionModifier())
        #else
        self
        #endif
    }
}

#if os(iOS)
import UIKit

private struct PicaxAppSceneIDEnvironmentKey: EnvironmentKey {
    static let defaultValue = UUID()
}

extension EnvironmentValues {
    var picaxAppSceneID: UUID {
        get { self[PicaxAppSceneIDEnvironmentKey.self] }
        set { self[PicaxAppSceneIDEnvironmentKey.self] = newValue }
    }
}

private struct AppLockProtectionModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var lock = AppLockService.shared
    @State private var sceneID = UUID()

    func body(content: Content) -> some View {
        let isObscured = scenePhase != .active
        let presentsLock = !isObscured && lock.isEnabled && lock.isLocked
        content
            .environment(\.picaxAppSceneID, sceneID)
            .background(AppBackgroundPrivacyBridge(isPresented: isObscured))
            .background(AppLockWindowBridge(lock: lock, isPresented: presentsLock, sceneID: sceneID))
            .onAppear { lock.scenePhaseChanged(scenePhase, sceneID: sceneID) }
            .onChange(of: scenePhase) { lock.scenePhaseChanged($0, sceneID: sceneID) }
            .onDisappear { lock.removeScene(sceneID) }
    }
}

/// Adds visual effects to existing app windows without changing their frame, safe area, or key status.
private struct AppBackgroundPrivacyBridge: UIViewRepresentable {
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

/// A scene-owned window covers navigation and modal presentations while the lock screen is active.
private struct AppLockWindowBridge: UIViewRepresentable {
    let lock: AppLockService
    let isPresented: Bool
    let sceneID: UUID

    func makeUIView(context: Context) -> AnchorView { AnchorView(lock: lock, sceneID: sceneID) }
    func updateUIView(_ view: AnchorView, context: Context) { view.setPresented(isPresented) }
    static func dismantleUIView(_ view: AnchorView, coordinator: Void) { view.tearDown() }

    final class AnchorView: UIView {
        private let lock: AppLockService
        private let sceneID: UUID
        private var shield: UIWindow?
        private weak var previousKeyWindow: UIWindow?
        private var isPresented = false

        init(lock: AppLockService, sceneID: UUID) {
            self.lock = lock
            self.sceneID = sceneID
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            updateShield()
        }

        func setPresented(_ presented: Bool) {
            isPresented = presented
            updateShield()
        }

        func tearDown() {
            restoreApplicationWindow()
            shield?.isHidden = true
            previousKeyWindow = nil
            shield?.rootViewController = nil
            shield = nil
        }

        private func restoreApplicationWindow() {
            guard shield?.isKeyWindow == true else { return }
            let scene = shield?.windowScene
            let target = previousKeyWindow ?? window ?? scene?.windows.first {
                $0 !== shield && !$0.isHidden
            }
            target?.makeKeyAndVisible()
        }

        private func updateShield() {
            guard let scene = window?.windowScene else { tearDown(); return }
            if shield?.windowScene !== scene { tearDown() }
            if isPresented, shield == nil {
                let shield = UIWindow(windowScene: scene)
                shield.windowLevel = .alert + 1
                shield.rootViewController = UIHostingController(rootView: AppLockScreen(lock: lock, sceneID: sceneID))
                shield.backgroundColor = .systemBackground
                self.shield = shield
            }
            if isPresented {
                if shield?.isKeyWindow != true {
                    previousKeyWindow = window ?? scene.windows.first {
                        $0.isKeyWindow && $0 !== shield
                    }
                    shield?.makeKeyAndVisible()
                } else {
                    shield?.isHidden = false
                }
            } else {
                restoreApplicationWindow()
                shield?.isHidden = true
                previousKeyWindow = nil
            }
        }
    }
}

private struct AppLockScreen: View {
    @ObservedObject var lock: AppLockService
    let sceneID: UUID

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.fill").font(.largeTitle).accessibilityHidden(true)
            Text("PicaX 已锁定").font(.title2.bold())
            if lock.isAuthenticating {
                ProgressView("正在验证身份")
            } else {
                Button("解锁") { Task { await lock.unlock(sceneID: sceneID) } }.buttonStyle(.borderedProminent)
            }
            if let message = lock.errorMessage { Text(message).font(.footnote).foregroundStyle(.secondary) }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .privacySensitive()
    }
}
#elseif os(macOS)
import AppKit

@MainActor
final class MacOSAppLockLifecycleController: ObservableObject {
    private var cancellables = Set<AnyCancellable>()

    init() {
        let center = NotificationCenter.default
        center.publisher(for: NSApplication.didResignActiveNotification)
            .sink { _ in
                Task { @MainActor in AppLockService.shared.applicationDidResignActive() }
            }
            .store(in: &cancellables)
        center.publisher(for: NSApplication.didBecomeActiveNotification)
            .sink { _ in
                Task { @MainActor in AppLockService.shared.applicationDidBecomeActive() }
            }
            .store(in: &cancellables)
    }
}

private struct MacOSAppLockProtectionModifier: ViewModifier {
    @ObservedObject private var lock = AppLockService.shared
    @AppStorage(AppAppearanceSettingsKey.colorScheme) private var colorScheme = AppAppearanceMode.system.rawValue

    private var appearanceMode: AppAppearanceMode {
        AppAppearanceMode(rawValue: colorScheme) ?? .system
    }

    func body(content: Content) -> some View {
        content.background(MacOSAppLockWindowBridge(lock: lock, appearanceMode: appearanceMode))
    }
}

private struct MacOSAppLockWindowBridge: NSViewRepresentable {
    let lock: AppLockService
    let appearanceMode: AppAppearanceMode

    func makeNSView(context: Context) -> AnchorView { AnchorView(lock: lock) }
    func updateNSView(_ view: AnchorView, context: Context) {
        view.update(isPresented: lock.shieldsContent, appearanceMode: appearanceMode)
    }
    static func dismantleNSView(_ view: AnchorView, coordinator: Void) { view.tearDown() }

    final class AnchorView: NSView {
        private let lock: AppLockService
        private var isPresented = false
        private var appearanceMode: AppAppearanceMode = .system
        private weak var hostWindow: NSWindow?
        private var shieldPanel: NSPanel?
        private var observers: [NSObjectProtocol] = []

        init(lock: AppLockService) {
            self.lock = lock
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            updateShield()
        }

        func update(isPresented: Bool, appearanceMode: AppAppearanceMode) {
            self.isPresented = isPresented
            self.appearanceMode = appearanceMode
            updateShield()
        }

        func tearDown() {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers.removeAll()
            let wasKeyWindow = shieldPanel?.isKeyWindow == true
            if let shieldPanel {
                hostWindow?.removeChildWindow(shieldPanel)
                shieldPanel.close()
            }
            shieldPanel = nil
            if wasKeyWindow {
                hostWindow?.makeKeyAndOrderFront(nil)
            }
        }

        private func updateShield() {
            guard let hostWindow = window else { tearDown(); return }
            self.hostWindow = hostWindow
            if isPresented {
                if shieldPanel == nil {
                    makeShieldPanel(for: hostWindow)
                }
                shieldPanel?.contentView = NSHostingView(
                    rootView: MacOSAppLockOverlay(lock: lock, appearanceMode: appearanceMode)
                )
                shieldPanel?.frame = hostWindow.frame
                if shieldPanel?.isVisible != true {
                    if lock.isObscured {
                        shieldPanel?.orderFront(nil)
                    } else {
                        shieldPanel?.makeKeyAndOrderFront(nil)
                    }
                }
            } else {
                let wasKeyWindow = shieldPanel?.isKeyWindow == true
                shieldPanel?.orderOut(nil)
                if wasKeyWindow {
                    hostWindow.makeKeyAndOrderFront(nil)
                }
            }
        }

        private func makeShieldPanel(for hostWindow: NSWindow) {
            let panel = NSPanel(
                contentRect: hostWindow.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            panel.level = .modalPanel
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.hidesOnDeactivate = false
            panel.worksWhenModal = true
            panel.isReleasedWhenClosed = false
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.contentView = NSHostingView(
                rootView: MacOSAppLockOverlay(lock: lock, appearanceMode: appearanceMode)
            )
            hostWindow.addChildWindow(panel, ordered: .above)
            shieldPanel = panel

            let center = NotificationCenter.default
            for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
                let observer = center.addObserver(forName: name, object: hostWindow, queue: .main) { [weak self, weak panel] _ in
                    guard let hostWindow = self?.hostWindow else { return }
                    panel?.frame = hostWindow.frame
                }
                observers.append(observer)
            }
        }
    }
}

private struct MacOSAppLockOverlay: View {
    @ObservedObject var lock: AppLockService
    let appearanceMode: AppAppearanceMode

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.fill")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text("PicaX 已锁定")
                .font(.title2.bold())

            if !lock.isObscured {
                if lock.isAuthenticating {
                    ProgressView("正在验证身份")
                } else {
                    Button("使用触控 ID 或密码解锁") {
                        Task { await lock.unlock() }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                }
                if let message = lock.errorMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 320)
                }
            }
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThickMaterial)
        .preferredColorScheme(appearanceMode.colorScheme)
        .privacySensitive()
    }
}
#endif
