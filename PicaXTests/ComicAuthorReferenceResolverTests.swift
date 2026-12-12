import XCTest
@testable import PicaX

final class ComicAuthorReferenceResolverTests: XCTestCase {
    func testStructuredAuthorGroupsPreserveIndependentQueriesAndRemoveDuplicates() {
        let first = ComicTagReference(
            title: "作者甲",
            query: "artist:first",
            platform: .eHentai,
            urlString: nil
        )
        let second = ComicTagReference(
            title: "作者乙",
            query: "artist:second",
            platform: .eHentai,
            urlString: nil
        )
        let unrelated = ComicTagReference(
            title: "全彩",
            query: "tag:full color",
            platform: .eHentai,
            urlString: nil
        )

        let references = ComicAuthorReferenceResolver.references(
            item: makeItem(platform: .eHentai, subtitle: "不应使用的上传者"),
            tagGroups: [
                ComicTagGroup(title: "画师", tags: [first, second]),
                ComicTagGroup(title: "作者", tags: [first]),
                ComicTagGroup(title: "标签", tags: [unrelated])
            ]
        )

        XCTAssertEqual(references, [first, second])
    }

    func testNamespacedArtistInGenericTagGroupIsRecognized() {
        let artist = ComicTagReference(
            title: "artist:alice",
            query: "artist:alice",
            platform: .eHentai,
            urlString: nil
        )
        let unrelated = ComicTagReference(
            title: "full color",
            query: "tag:full color",
            platform: .eHentai,
            urlString: nil
        )
        let references = ComicAuthorReferenceResolver.references(
            item: makeItem(platform: .eHentai, subtitle: ""),
            tagGroups: [ComicTagGroup(title: "标签", tags: [artist, unrelated])]
        )
        XCTAssertEqual(references, [artist])
    }

    func testTrustedSubtitleFallbackUsesPlatformSpecificQuery() {
        let cases: [(platform: ComicPlatform, expectedQuery: String)] = [
            (.picacg, "picacg:a:Example Author"),
            (.jmComic, "Example Author"),
            (.hitomi, "artist:example author")
        ]

        for testCase in cases {
            let references = ComicAuthorReferenceResolver.references(
                item: makeItem(platform: testCase.platform, subtitle: " Example Author "),
                tagGroups: []
            )
            XCTAssertEqual(references.map(\.title), ["Example Author"], testCase.platform.title)
            XCTAssertEqual(references.map(\.query), [testCase.expectedQuery], testCase.platform.title)
        }
    }

    func testPlatformsWithoutTrustedSubtitleFallbackDoNotCreateAuthorLink() {
        for platform in [ComicPlatform.nhentai, .eHentai, .htManga, .copyManga, .local] {
            let references = ComicAuthorReferenceResolver.references(
                item: makeItem(platform: platform, subtitle: "非作者副标题"),
                tagGroups: []
            )
            XCTAssertTrue(references.isEmpty, platform.title)
        }
    }

    func testNhentaiStructuredArtistIsPreserved() {
        let artist = ComicTagReference(
            title: "Structured Artist",
            query: "Structured Artist",
            platform: .nhentai,
            urlString: nil
        )
        let references = ComicAuthorReferenceResolver.references(
            item: makeItem(platform: .nhentai, subtitle: "日文标题或扫本组"),
            tagGroups: [ComicTagGroup(title: "作者", tags: [artist])]
        )
        XCTAssertEqual(references, [artist])
    }

    func testPlaceholderSubtitlesDoNotCreateAuthorLink() {
        for (platform, subtitle) in [
            (ComicPlatform.picacg, "Unknown"),
            (.jmComic, "unknown"),
            (.hitomi, "N/A"),
            (.hitomi, "n/a")
        ] {
            let references = ComicAuthorReferenceResolver.references(
                item: makeItem(platform: platform, subtitle: subtitle),
                tagGroups: []
            )
            XCTAssertTrue(references.isEmpty, "\(platform.title): \(subtitle)")
        }
    }

    private func makeItem(platform: ComicPlatform, subtitle: String) -> ComicListItem {
        ComicListItem(
            id: "author-test",
            platform: platform,
            title: "作者测试",
            subtitle: subtitle,
            coverURLString: "",
            tags: [],
            pageCount: nil,
            likesCount: nil,
            favoriteDate: nil
        )
    }
}
