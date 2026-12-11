import XCTest
@testable import PicaX

final class HtMangaLoginTests: XCTestCase {
    func testAuthenticatedUserPageIsAccepted() {
        let html = "<html><body>会员中心 · 我的收藏 · 退出登录</body></html>"
        XCTAssertTrue(ComicContentService.isAuthenticatedHtMangaUserPage(html))
    }

    func testLoginRequiredPageIsRejected() {
        let html = "<div class=\"title title_c\">您沒有權限，需要登錄！</div><a href=\"/users-login.html\">點擊這裡登錄</a>"
        XCTAssertFalse(ComicContentService.isAuthenticatedHtMangaUserPage(html))
    }

    func testLoginFormIsRejected() {
        let html = "<form action=\"/users-check_login.html\"><input name=\"login_name\" /></form>"
        XCTAssertFalse(ComicContentService.isAuthenticatedHtMangaUserPage(html))
    }

    func testSimplifiedChineseLoginRequiredPageIsRejected() {
        let html = "<div>您没有权限，需要登录</div>"
        XCTAssertFalse(ComicContentService.isAuthenticatedHtMangaUserPage(html))
    }
}
