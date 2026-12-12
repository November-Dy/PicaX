import XCTest
@testable import PicaX

@MainActor
final class JmAPIEndpointDiscoveryTests: XCTestCase {
    func testDomainPayloadKeepsEveryValidServerInOrder() throws {
        let payload = #"""
        {
            "Server": [
                "www.cdnutc.club",
                "https://www.cdnutc.cc/",
                "www.cdngwc.net",
                "www.cdngwc.club",
                "www.cdnutc.me",
                "www.cdnutc.club",
                ""
            ]
        }
        """#

        XCTAssertEqual(
            try ComicContentService.jmAPIBaseURLs(fromDomainPayload: payload),
            [
                "https://www.cdnutc.club",
                "https://www.cdnutc.cc",
                "https://www.cdngwc.net",
                "https://www.cdngwc.club",
                "https://www.cdnutc.me"
            ]
        )
    }

    func testFallbackServersMatchRemoteServerList() {
        XCTAssertEqual(
            JmAPIEndpoint.fallbackBaseURLs,
            [
                "https://www.cdnutc.club",
                "https://www.cdnutc.cc",
                "https://www.cdngwc.net",
                "https://www.cdngwc.club"
            ]
        )
    }
}
