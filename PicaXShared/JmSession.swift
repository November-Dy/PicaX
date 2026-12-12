import Foundation

nonisolated struct JmSession: Sendable {
    let baseURL: String
    let userID: String?
    let cookies: HTTPCookieStorage

    var activeCookies: [HTTPCookie] {
        guard let url = URL(string: baseURL) else { return [] }
        return cookies.cookies(for: url) ?? []
    }

    var hasAVS: Bool {
        activeCookies.contains { $0.name == "AVS" && !$0.value.isEmpty }
    }

    static func loginBody(username: String, password: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        let name = username.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        let pass = password.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        return "username=\(name)&password=\(pass)"
    }

    static func rejected(_ envelope: [String: Any]) -> Bool {
        envelope["code"] as? Int == 401 || envelope["code"] as? String == "401"
    }
}

nonisolated struct JmSessionExpired: LocalizedError {
    var errorDescription: String? { "JMComic 登录已失效，请重新登录或更新 Cookie。" }
}

@MainActor
final class JmSessionController {
    static let shared = JmSessionController()

    struct Identity: Equatable {
        let username: String
        let loggedInAt: Date
    }

    var onUpdate: ((Identity, JmSession) -> Void)?
    private var current: (id: Identity, session: JmSession)?
    private let logins = AsyncRequestCoalescer<JmSession>()

    func reset() {
        current = nil
    }

    // Retry only the rejected request. A favorite toggle or comment must never
    // be repeated just because a later request in the same operation failed.
    func perform<T>(
        id: Identity,
        restore: () -> JmSession,
        login: @escaping @MainActor @Sendable () async throws -> JmSession,
        request: (JmSession) async throws -> T
    ) async throws -> T {
        if current?.id != id {
            current = (id, restore())
        }
        let previous = current?.session
        if let previous, previous.hasAVS {
            let before = previous.activeCookies
            do {
                let result = try await request(previous)
                if before != previous.activeCookies, previous.hasAVS,
                   current?.session.cookies === previous.cookies {
                    onUpdate?(id, previous)
                }
                return result
            } catch is JmSessionExpired {
                // AVS can be revoked on the server before the cookie expires.
            }
        }
        try Task.checkCancellation()
        guard let active = current, active.id == id else { throw CancellationError() }
        let renewed: JmSession
        if active.session.cookies !== previous?.cookies {
            renewed = active.session
        } else {
            renewed = try await logins.value(for: "\(id.loggedInAt.timeIntervalSinceReferenceDate):\(id.username)") {
                try await login()
            }
        }
        try Task.checkCancellation()
        guard current?.id == id else { throw CancellationError() }
        current = (id, renewed)
        let result = try await request(renewed)
        if current?.session.cookies === renewed.cookies, renewed.hasAVS {
            onUpdate?(id, renewed)
        }
        return result
    }
}
