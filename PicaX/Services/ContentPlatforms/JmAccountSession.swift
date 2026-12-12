import Foundation

extension ComicContentService {
    func jmLogin(username: String, password: String) async throws -> JmSession {
        let body = JmSession.loginBody(username: username, password: password)
        var lastError: Error?
        for baseURL in jmBaseURLs {
            let cookies = HTTPCookieStorage.makeEphemeral()
            do {
                let json = try await jmJSON(path: "login", method: "POST", body: body, cookies: cookies, baseURL: baseURL)
                guard let dict = json as? [String: Any], jmString(dict["username"])?.nilIfEmpty != nil else {
                    throw ComicContentError.invalidResponse("JMComic 登录响应缺少用户信息。")
                }
                let session = JmSession(baseURL: baseURL, userID: jmString(dict["uid"]), cookies: cookies)
                guard session.hasAVS else { throw PlatformAccountError.emptyCredential }
                return session
            } catch where error.isTaskCancellation {
                throw error
            } catch ComicContentError.loginRequired(let message) {
                throw ComicContentError.loginRequired(message)
            } catch {
                lastError = error
            }
        }
        throw lastError ?? ComicContentError.loginRequired("JMComic 登录失败。")
    }

    func jmAccountJSON(
        account: PlatformAccount,
        path: String,
        method: String = "GET",
        body: String? = nil
    ) async throws -> Any {
        let credential = account.credential
        let bases = jmBaseURLs
        return try await JmSessionController.shared.perform(
            id: .init(username: account.username, loggedInAt: account.loggedInAt),
            restore: {
                let base = credential.baseURL?.nilIfEmpty ?? bases[0]
                let retired = !bases.contains(base) && credential.password?.nilIfEmpty != nil
                return JmSession(
                    baseURL: base, userID: credential.profile?.username,
                    cookies: retired ? .makeEphemeral() : credential.cookieStorage()
                )
            },
            login: {
                guard let password = credential.password?.nilIfEmpty else { throw JmSessionExpired() }
                return try await jmLogin(username: account.username, password: password)
            },
            request: { session in
                try await jmJSON(path: path, method: method, body: body, cookies: session.cookies, baseURL: session.baseURL)
            }
        )
    }
}

extension PlatformAccountService {
    func saveJmSession(for id: JmSessionController.Identity, session: JmSession) {
        guard var account = accounts[.jmComic], account.username == id.username,
              account.loggedInAt == id.loggedInAt else { return }
        account.credential.baseURL = session.baseURL
        account.credential.cookies = session.activeCookies.map(StoredHTTPCookie.init(cookie:))
        if let userID = session.userID { account.credential.profile?.username = userID }
        guard account != accounts[.jmComic] else { return }
        try? saveValidatedAccount(account)
    }
}
