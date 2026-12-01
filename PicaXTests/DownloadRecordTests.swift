import XCTest
@testable import PicaX

@MainActor
final class DownloadRecordTests: XCTestCase {
    func testFullyDownloadedRequiresEveryKnownChapter() {
        XCTAssertFalse(makeRecord(totalChapterCount: 0, downloadedChapterCount: 0).isFullyDownloaded)
        XCTAssertFalse(makeRecord(totalChapterCount: 2, downloadedChapterCount: 1).isFullyDownloaded)
        XCTAssertTrue(makeRecord(totalChapterCount: 2, downloadedChapterCount: 2).isFullyDownloaded)
    }

    func testRemovingMiddleChapterKeepsOtherChaptersAndRecalculatesSize() {
        var record = makeRecord(totalChapterCount: 3, downloadedChapterCount: 3)
        for index in record.chapters.indices {
            record.chapters[index].bytes = Int64((index + 1) * 100)
        }
        let deletionDate = Date(timeIntervalSince1970: 1_000)

        let updatedRecord = DownloadService.recordByRemovingChapter(
            1,
            from: record,
            updatedAt: deletionDate
        )

        XCTAssertEqual(updatedRecord?.chapters.map(\.index), [0, 2])
        XCTAssertEqual(updatedRecord?.totalBytes, 400)
        XCTAssertEqual(updatedRecord?.totalChapterCount, 3)
        XCTAssertEqual(updatedRecord?.updatedAt, deletionDate)
        XCTAssertEqual(updatedRecord?.isFullyDownloaded, false)
    }

    func testRemovingLastChapterRemovesWholeRecord() {
        let record = makeRecord(totalChapterCount: 3, downloadedChapterCount: 1)
        XCTAssertNil(DownloadService.recordByRemovingChapter(0, from: record))
    }

    func testChapterRemovalRejectsDownloadTasksAndMissingChapters() {
        let record = makeRecord(totalChapterCount: 3, downloadedChapterCount: 3)

        XCTAssertThrowsError(try DownloadService.chapterForRemoval(
            in: record,
            chapterIndex: 1,
            hasDownloadTask: true
        )) { error in
            XCTAssertEqual(error as? DownloadedChapterRemovalError, .downloadTaskExists)
        }
        XCTAssertThrowsError(try DownloadService.chapterForRemoval(
            in: record,
            chapterIndex: 99,
            hasDownloadTask: false
        )) { error in
            XCTAssertEqual(error as? DownloadedChapterRemovalError, .chapterNotFound)
        }
    }

    func testChapterDirectoryRemovalKeepsSiblingChaptersAndCover() throws {
        let fileManager = FileManager.default
        let comicDirectory = fileManager.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let chapterDirectories = (0..<3).map { index in
            comicDirectory.appendingPathComponent("chapter-\(index)", isDirectory: true)
        }
        defer { try? fileManager.removeItem(at: comicDirectory) }

        for directory in chapterDirectories {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data("page".utf8).write(to: directory.appendingPathComponent("0001.jpg"))
        }
        let coverURL = comicDirectory.appendingPathComponent("cover.jpg")
        try Data("cover".utf8).write(to: coverURL)

        try DownloadService.removeDownloadDirectoryIfPresent(
            at: chapterDirectories[1],
            fileManager: fileManager
        )

        XCTAssertTrue(fileManager.fileExists(atPath: chapterDirectories[0].path))
        XCTAssertFalse(fileManager.fileExists(atPath: chapterDirectories[1].path))
        XCTAssertTrue(fileManager.fileExists(atPath: chapterDirectories[2].path))
        XCTAssertTrue(fileManager.fileExists(atPath: coverURL.path))
    }

    func testRemovingMissingChapterDirectoryDoesNotFail() {
        let missingDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)

        XCTAssertNoThrow(try DownloadService.removeDownloadDirectoryIfPresent(at: missingDirectory))
        XCTAssertFalse(FileManager.default.fileExists(atPath: missingDirectory.path))
    }

    private func makeRecord(totalChapterCount: Int, downloadedChapterCount: Int) -> DownloadRecord {
        let item = ComicListItem(
            id: "download-test",
            platform: .picacg,
            title: "下载测试",
            subtitle: "",
            coverURLString: "",
            tags: [],
            pageCount: nil,
            likesCount: nil,
            favoriteDate: nil
        )
        let chapters = (0..<downloadedChapterCount).map { index in
            DownloadedChapterRecord(
                index: index,
                chapter: ComicChapter(id: "chapter-\(index)", title: "第 \(index + 1) 章", subtitle: nil),
                pageCount: 1,
                bytes: 1,
                downloadedAt: .distantPast
            )
        }
        return DownloadRecord(
            item: item,
            chapters: chapters,
            totalChapterCount: totalChapterCount,
            totalBytes: Int64(downloadedChapterCount),
            directoryName: "download-test",
            coverFileName: nil,
            detail: nil,
            comments: [],
            updatedAt: .distantPast
        )
    }
}
