import Foundation

extension ComicDetailInfo {
    var authorReferences: [ComicTagReference] {
        ComicAuthorReferenceResolver.references(for: self)
    }
}

enum ComicAuthorReferenceResolver {
    static func references(for detail: ComicDetailInfo) -> [ComicTagReference] {
        references(item: detail.item, tagGroups: detail.tagGroups)
    }

    static func references(
        item: ComicListItem,
        tagGroups: [ComicTagGroup]
    ) -> [ComicTagReference] {
        var seen = Set<String>()
        let structuredReferences = tagGroups
            .flatMap { group in
                isAuthorGroup(group)
                    ? group.tags
                    : group.tags.filter(isNamespacedAuthor)
            }
            .filter { reference in
                let title = reference.title.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty,
                      !reference.query.isEmpty || reference.urlString?.isEmpty == false else {
                    return false
                }
                return seen.insert(reference.id).inserted
            }
        if !structuredReferences.isEmpty {
            return structuredReferences
        }

        let subtitle = item.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let placeholderSubtitles: Set<String> = ["unknown", "n/a"]
        guard !subtitle.isEmpty,
              !placeholderSubtitles.contains(subtitle.lowercased()),
              let query = fallbackQuery(for: subtitle, platform: item.platform) else {
            return []
        }
        return [ComicTagReference(
            title: subtitle,
            query: query,
            platform: item.platform,
            urlString: nil
        )]
    }

    private static func isNamespacedAuthor(_ reference: ComicTagReference) -> Bool {
        reference.query.lowercased().hasPrefix("artist:")
    }

    private static func isAuthorGroup(_ group: ComicTagGroup) -> Bool {
        let title = group.title.lowercased()
        return title.contains("作者") || title.contains("artist") || title.contains("画师")
    }

    private static func fallbackQuery(for author: String, platform: ComicPlatform) -> String? {
        switch platform {
        case .picacg:
            "picacg:a:\(author)"
        case .jmComic:
            author
        case .hitomi:
            "artist:\(author.lowercased())"
        case .nhentai, .eHentai, .htManga, .copyManga, .local:
            nil
        }
    }
}
