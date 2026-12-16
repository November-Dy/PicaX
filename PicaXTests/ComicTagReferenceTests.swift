import XCTest
@testable import PicaX

final class ComicTagReferenceTests: XCTestCase {
    func testPicacgSpecialQueryUsesDisplayTitleForGeneralSearch() {
        let tag = ComicTagReference(
            title: "作者甲",
            query: "picacg:a:作者甲",
            platform: .picacg,
            urlString: nil
        )
        XCTAssertEqual(tag.generalSearchQuery, "作者甲")
    }

    func testNamespacedTagQueryIsPreserved() {
        let tag = ComicTagReference(
            title: "alice",
            query: "artist:alice",
            platform: .eHentai,
            urlString: nil
        )
        XCTAssertEqual(tag.generalSearchQuery, "artist:alice")
    }

    func testEmptyQueryFallsBackToDisplayTitle() {
        let tag = ComicTagReference(
            title: "标签",
            query: "",
            platform: .jmComic,
            urlString: nil
        )
        XCTAssertEqual(tag.generalSearchQuery, "标签")
    }
}
