import Foundation

extension WatchComicAPIClient {
    func copyMangaItems(_ listing: CopyMangaClient.Listing, page: Int) async throws -> [WatchComicItem] {
        try await copyManga.comics(listing, page: page).map { $0.watchItem() }
    }

    func loadCopyMangaDetail(item: WatchComicItem) async throws -> WatchComicDetailInfo {
        let (comic, entries) = try await copyManga.detail(id: item.id)
        let groups = [
            WatchTagGroup(title: "作者", tags: comic.authors.map {
                WatchTagItem(title: $0, query: $0, platform: .copyManga)
            }),
            WatchTagGroup(title: "题材", tags: (comic.theme ?? []).map {
                WatchTagItem(title: $0.name, query: "theme:\($0.pathWord)", platform: .copyManga)
            })
        ].filter { !$0.tags.isEmpty }
        return WatchComicDetailInfo(
            item: comic.watchItem(favoriteDate: item.favoriteDate),
            description: comic.brief ?? "",
            metadata: [WatchDetailMetadata(title: "章节", value: "\(entries.count)")],
            tagGroups: groups,
            chapters: entries.map { WatchChapterItem(id: $0.chapter.uuid, title: $0.chapter.name, subtitle: $0.group) },
            related: [],
            updatedText: comic.datetimeUpdated
        )
    }

    func loadCopyMangaCategories() async throws -> [WatchCategoryItem] {
        try await copyManga.themes().map {
            WatchCategoryItem(title: $0.name, query: "theme:\($0.pathWord)", platform: .copyManga,
                              subtitle: "拷贝漫画", groupTitle: "题材")
        }
    }
}

private extension CopyMangaComic {
    func watchItem(favoriteDate: Date? = nil) -> WatchComicItem {
        WatchComicItem(
            id: pathWord, platform: .copyManga, title: name, subtitle: authors.joined(separator: "、"),
            coverURLString: cover, tags: themes, pageCount: nil, favoriteDate: favoriteDate
        )
    }
}
