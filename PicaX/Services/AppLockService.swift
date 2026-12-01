#if os(iOS)
import Combine
import LocalAuthentication
import SwiftUI

@MainActor
final class AppLockService: ObservableObject {
    static let shared = AppLockService()
    static let enabledKey = "settings.appLock.enabled"
    static let timeoutKey = "settings.appLock.backgroundTimeout"

    @Published private(set) var isEnabled: Bool
    @Published private(set) var isLocked: Bool
    @Published private(set) var isAuthenticating = false
    @Published private(set) var errorMessage: String?
    private var backgroundDates: [UUID: Date] = [:]
    private var context: LAContext?
    private var authenticationSceneID: UUID?

    private init() {
        let enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        isEnabled = enabled
        isLocked = enabled
    }

    func scenePhaseChanged(_ phase: ScenePhase, sceneID: UUID) {
        switch phase {
        case .inactive:
            break
        case .background:
            if authenticationSceneID == sceneID {
                context?.invalidate()
            }
            guard isEnabled else { return }
            if backgroundDates[sceneID] == nil { backgroundDates[sceneID] = Date() }
        case .active:
            if isEnabled, let backgroundDate = backgroundDates[sceneID] {
                let timeout = max(UserDefaults.standard.double(forKey: Self.timeoutKey), 0)
                if Date().timeIntervalSince(backgroundDate) >= timeout { isLocked = true }
            }
            backgroundDates[sceneID] = nil
            // Cancellation leaves the unlock button available without prompting in a loop.
        @unknown default: break
        }
    }

    func removeScene(_ sceneID: UUID) {
        if authenticationSceneID == sceneID {
            context?.invalidate()
        }
        backgroundDates[sceneID] = nil
    }

    func unlock(sceneID: UUID) async {
        guard isLocked else { return }
        if await authenticate(reason: "解锁 PicaX 以查看内容", sceneID: sceneID) {
            isLocked = false
        }
    }

    func setEnabled(_ enabled: Bool, sceneID: UUID) async {
        guard enabled != isEnabled else { return }
        guard await authenticate(
            reason: enabled ? "验证身份以启用 PicaX 应用锁" : "验证身份以关闭 PicaX 应用锁",
            sceneID: sceneID
        ) else { return }
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
        isEnabled = enabled
        isLocked = false
        backgroundDates.removeAll()
    }

    func lockNow() {
        guard isEnabled else { return }
        isLocked = true
        errorMessage = nil
    }

    private func authenticate(reason: String, sceneID: UUID) async -> Bool {
        guard !isAuthenticating else { return false }
        errorMessage = nil
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            errorMessage = error?.localizedDescription ?? "请先在设备设置中配置密码或生物识别。"
            return false
        }
        self.context = context
        authenticationSceneID = sceneID
        isAuthenticating = true
        defer {
            isAuthenticating = false
            authenticationSceneID = nil
            self.context = nil
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
#endif
