#if os(iOS) || os(macOS)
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
    #if os(macOS)
    @Published private(set) var isObscured = false
    private var backgroundDate: Date?
    private var phase: ScenePhase = .inactive
    #else
    private var backgroundDates: [UUID: Date] = [:]
    private var authenticationSceneID: UUID?
    #endif
    private var context: LAContext?

    private init() {
        let enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        isEnabled = enabled
        isLocked = enabled
    }

    #if os(macOS)
    var shieldsContent: Bool { isEnabled && (isLocked || isObscured) }

    func scenePhaseChanged(_ phase: ScenePhase) {
        self.phase = phase
        guard isEnabled else { return }
        switch phase {
        case .inactive:
            isObscured = true
            if backgroundDate == nil { backgroundDate = Date() }
        case .background:
            isObscured = true
            if backgroundDate == nil { backgroundDate = Date() }
            context?.invalidate()
        case .active:
            if let backgroundDate {
                let timeout = max(UserDefaults.standard.double(forKey: Self.timeoutKey), 0)
                if Date().timeIntervalSince(backgroundDate) >= timeout { isLocked = true }
            }
            backgroundDate = nil
            isObscured = false
        @unknown default: break
        }
    }

    func applicationDidResignActive() {
        scenePhaseChanged(.inactive)
    }

    func applicationDidBecomeActive() {
        scenePhaseChanged(.active)
    }

    func unlock() async {
        guard isLocked, phase == .active else { return }
        if await authenticate(reason: "解锁 PicaX 以查看内容", sceneID: nil), phase != .background {
            isLocked = false
        }
    }

    func setEnabled(_ enabled: Bool) async {
        guard enabled != isEnabled else { return }
        guard await authenticate(
            reason: enabled ? "验证身份以启用 PicaX 应用锁" : "验证身份以关闭 PicaX 应用锁",
            sceneID: nil
        ) else { return }
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
        isEnabled = enabled
        isLocked = false
        isObscured = false
        backgroundDate = nil
    }
    #else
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
    #endif

    func lockNow() {
        guard isEnabled else { return }
        isLocked = true
        errorMessage = nil
    }

    private func authenticate(reason: String, sceneID: UUID?) async -> Bool {
        guard !isAuthenticating else { return false }
        errorMessage = nil
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            errorMessage = error?.localizedDescription ?? "请先在设备设置中配置密码或生物识别。"
            return false
        }
        self.context = context
        #if os(iOS)
        authenticationSceneID = sceneID
        #endif
        isAuthenticating = true
        defer {
            isAuthenticating = false
            #if os(iOS)
            authenticationSceneID = nil
            #endif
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
