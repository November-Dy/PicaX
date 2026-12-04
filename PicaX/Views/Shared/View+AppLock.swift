import SwiftUI

extension View {
    @ViewBuilder
    func picaxAppLockProtection() -> some View {
        #if os(iOS)
        modifier(AppLockProtectionModifier())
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
        let isPresented = isObscured || (lock.isEnabled && lock.isLocked)
        content
            .environment(\.picaxAppSceneID, sceneID)
            .blur(radius: isObscured ? 32 : 0)
            .background(AppLockWindowBridge(
                lock: lock,
                isPresented: isPresented,
                isObscured: isObscured,
                sceneID: sceneID
            ))
            .onAppear { lock.scenePhaseChanged(scenePhase, sceneID: sceneID) }
            .onChange(of: scenePhase) { lock.scenePhaseChanged($0, sceneID: sceneID) }
            .onDisappear { lock.removeScene(sceneID) }
    }
}

/// A scene-owned window covers navigation and modal presentations without destroying either.
private struct AppLockWindowBridge: UIViewRepresentable {
    let lock: AppLockService
    let isPresented: Bool
    let isObscured: Bool
    let sceneID: UUID
    func makeUIView(context: Context) -> AnchorView { AnchorView(lock: lock, isObscured: isObscured, sceneID: sceneID) }
    func updateUIView(_ view: AnchorView, context: Context) {
        view.setPresented(isPresented, isObscured: isObscured)
    }
    static func dismantleUIView(_ view: AnchorView, coordinator: Void) { view.tearDown() }

    final class AnchorView: UIView {
        private let lock: AppLockService
        private var shield: UIWindow?
        private weak var previousKeyWindow: UIWindow?
        private var isPresented = false
        private var isObscured: Bool
        private let sceneID: UUID

        init(lock: AppLockService, isObscured: Bool, sceneID: UUID) {
            self.lock = lock
            self.isObscured = isObscured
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

        func setPresented(_ presented: Bool, isObscured: Bool) {
            self.isPresented = presented
            self.isObscured = isObscured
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
                let controller = UIHostingController(rootView: AppLockShieldContent(lock: lock, isObscured: isObscured, sceneID: sceneID))
                controller.view.backgroundColor = .clear
                shield.rootViewController = controller
                shield.backgroundColor = .clear
                shield.isOpaque = false
                self.shield = shield
            }
            if let controller = shield?.rootViewController as? UIHostingController<AppLockShieldContent> {
                controller.rootView = AppLockShieldContent(lock: lock, isObscured: isObscured, sceneID: sceneID)
            }
            if isPresented {
                if isObscured {
                    // Passive privacy overlays must not steal the application's key window.
                    shield?.isHidden = false
                } else if shield?.isKeyWindow != true {
                    previousKeyWindow = window ?? scene.windows.first {
                        $0.isKeyWindow && $0 !== shield
                    }
                    shield?.makeKeyAndVisible()
                }
            } else {
                restoreApplicationWindow()
                shield?.isHidden = true
                previousKeyWindow = nil
            }
        }
    }
}

private struct AppLockShieldContent: View {
    @ObservedObject var lock: AppLockService
    let isObscured: Bool
    let sceneID: UUID

    var body: some View {
        if isObscured {
            AppBackgroundPrivacyShield()
        } else {
            AppLockScreen(lock: lock, sceneID: sceneID)
        }
    }
}

private struct AppBackgroundPrivacyShield: View {
    var body: some View {
        Rectangle()
            .fill(.thickMaterial)
            .overlay(Color(uiColor: .systemBackground).opacity(0.35))
            .ignoresSafeArea()
            .privacySensitive()
            .accessibilityLabel("隐私保护")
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
#endif
