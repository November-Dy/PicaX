import Foundation

nonisolated struct CopyMangaTag: Decodable, Sendable {
    let name: String
    let pathWord: String
}

nonisolated struct CopyMangaComic: Decodable, Sendable {
    let pathWord: String
    let name: String
    let cover: String?
    let author: [CopyMangaTag]?
    let theme: [CopyMangaTag]?
    let brief: String?
    let datetimeUpdated: String?

    var authors: [String] { author?.map(\.name) ?? [] }
    var themes: [String] { theme?.map(\.name) ?? [] }
}

nonisolated struct CopyMangaDetail: Decodable, Sendable {
    let comic: CopyMangaComic
    let groups: [String: CopyMangaTag]
}

nonisolated struct CopyMangaChapter: Decodable, Sendable {
    let uuid: String
    let name: String
}

nonisolated struct CopyMangaChapterEntry: Sendable {
    let chapter: CopyMangaChapter
    let group: String?
}

nonisolated struct CopyMangaPage<Item: Decodable>: Decodable {
    let list: [Item]
    let total: Int
    let offset: Int
}

nonisolated struct CopyMangaReader: Decodable {
    struct Chapter: Decodable {
        struct Page: Decodable { let url: String }
        let contents: [Page]?
    }

    let chapter: Chapter?
    let isLock: Bool?
    let isBanned: Bool?
}

nonisolated struct CopyMangaResponse<Value: Decodable>: Decodable {
    let code: Int
    let message: String?
    let results: Value?
}
