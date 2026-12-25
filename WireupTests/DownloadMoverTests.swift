import Foundation
import Testing

final class DownloadMoverTests {

    private let root: URL
    private let downloads: URL
    private let iCloudDrive: URL
    private let destination: URL
    private let mover: DownloadMover
    private let start = Date.now.addingTimeInterval(-60)

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "WireupTests-\(UUID().uuidString)")
        downloads = root.appending(path: "Downloads")
        iCloudDrive = root.appending(path: "iCloud")
        destination = iCloudDrive.appending(path: "Downloads")
        try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: iCloudDrive, withIntermediateDirectories: true)
        mover = DownloadMover(
            source: downloads,
            destination: destination,
            createDestinationIfParentExists: true,
            settleTime: 5
        )
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    private func write(_ name: String, _ contents: String = "data") throws {
        try Data(contents.utf8).write(to: downloads.appending(path: name))
    }

    private func scanUntilSettled(rules: [ExclusionRule] = []) async -> DownloadMover.ScanResult {
        let now = Date.now
        _ = await mover.scan(rules: rules, addedSince: start, now: now)
        return await mover.scan(rules: rules, addedSince: start, now: now.addingTimeInterval(6))
    }

    private var remaining: Set<String> {
        get throws { Set(try FileManager.default.contentsOfDirectory(atPath: downloads.path)) }
    }

    private func moved(_ name: String) throws -> String {
        try String(contentsOf: iCloudDrive.appending(path: "Downloads/\(name)"), encoding: .utf8)
    }

    @Test func movesSettledFile() async throws {
        try write("report.pdf")
        let now = Date.now
        let first = await mover.scan(rules: [], addedSince: start, now: now)
        #expect(first.moved.isEmpty && first.isWaitingForFiles)
        let second = await mover.scan(rules: [], addedSince: start, now: now.addingTimeInterval(6))
        #expect(second.moved == ["report.pdf"] && !second.isWaitingForFiles)
        #expect(try moved("report.pdf") == "data")
        #expect(try remaining.isEmpty)
    }

    @Test func waitsWhileFileGrows() async throws {
        let now = Date.now
        try write("movie.mp4", "a")
        _ = await mover.scan(rules: [], addedSince: start, now: now)
        try write("movie.mp4", "ab")
        let growing = await mover.scan(rules: [], addedSince: start, now: now.addingTimeInterval(6))
        #expect(growing.moved.isEmpty && growing.isWaitingForFiles)
        let settled = await mover.scan(rules: [], addedSince: start, now: now.addingTimeInterval(12))
        #expect(settled.moved == ["movie.mp4"])
    }

    @Test func keepsBuiltInExclusions() async throws {
        let names: Set = [
            "iPhone.ipsw", "Restore.IPSW", "Xcode_27.xip", "a.crdownload", "b.part", ".hidden"
        ]
        for name in names { try write(name) }
        try write("placeholder.zip", "")
        for folder in ["Some.app", "App.xcarchive", "Folder", "c.zip.download"] {
            try FileManager.default.createDirectory(
                at: downloads.appending(path: folder), withIntermediateDirectories: false
            )
        }
        let before = try remaining
        #expect(await scanUntilSettled() == DownloadMover.ScanResult())
        #expect(try remaining == before)
    }

    @Test func keepsFilesMatchingRules() async throws {
        try write("disk.DMG")
        try write("backup.tar.gz")
        try write("My Draft.txt")
        try write("large.bin", String(repeating: "x", count: 3_000))
        try write("photo.jpg", String(repeating: "x", count: 2_000))
        try write("tiny.txt")
        let result = await scanUntilSettled(rules: [
            ExclusionRule(condition: .fileExtension("dmg")),
            ExclusionRule(condition: .fileExtension("tar.gz")),
            ExclusionRule(condition: .nameContains("draft")),
            ExclusionRule(condition: .largerThan(FileSize(amount: 2.5, unit: .kilobytes))),
            ExclusionRule(condition: .smallerThan(FileSize(amount: 1, unit: .kilobytes)))
        ])
        #expect(result.moved == ["photo.jpg"])
    }

    @Test func leavesFilesFromBeforeFirstLaunch() async throws {
        try write("old.pdf")
        let future = Date.now.addingTimeInterval(60)
        _ = await mover.scan(rules: [], addedSince: future, now: .now)
        let result = await mover.scan(rules: [], addedSince: future, now: .now.addingTimeInterval(6))
        #expect(result == DownloadMover.ScanResult())
        #expect(try remaining == ["old.pdf"])
    }

    @Test func numbersDuplicatesInsteadOfReplacing() async throws {
        for contents in ["one", "two", "three"] {
            try write("notes.txt", contents)
            _ = await scanUntilSettled()
        }
        #expect(try moved("notes.txt") == "one")
        #expect(try moved("notes 2.txt") == "two")
        #expect(try moved("notes 3.txt") == "three")
    }

    @Test func doesNotCreateMissingICloudDrive() async throws {
        try FileManager.default.removeItem(at: iCloudDrive)
        try write("report.pdf")
        #expect(await scanUntilSettled().problem == .destinationUnavailable)
        #expect(try remaining == ["report.pdf"])
        #expect(!FileManager.default.fileExists(atPath: iCloudDrive.path))
    }

    @Test func doesNotCreateMissingCustomDestination() async throws {
        let customDestination = root.appending(path: "CustomDestination")
        await mover.configure(
            source: downloads,
            destination: customDestination,
            createDestinationIfParentExists: false
        )
        try write("report.pdf")
        #expect(await scanUntilSettled().problem == .destinationUnavailable)
        #expect(try remaining == ["report.pdf"])
        #expect(!FileManager.default.fileExists(atPath: customDestination.path))
    }

    @Test func reportsMissingSource() async throws {
        try FileManager.default.removeItem(at: downloads)
        #expect(await scanUntilSettled().problem == .sourceUnavailable)
    }

    @Test func reportsSameFolderAndLeavesFilesUntouched() async throws {
        await mover.configure(
            source: downloads,
            destination: downloads,
            createDestinationIfParentExists: false
        )
        try write("report.pdf")
        #expect(await scanUntilSettled().problem == .sameFolder)
        #expect(try remaining == ["report.pdf"])
    }

    @Test func switchesSourceAndDestinationFolders() async throws {
        let customSource = root.appending(path: "CustomSource")
        let customDestination = root.appending(path: "CustomDestination")
        try FileManager.default.createDirectory(at: customSource, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: customDestination, withIntermediateDirectories: true)
        await mover.configure(
            source: customSource,
            destination: customDestination,
            createDestinationIfParentExists: false
        )
        try Data("hello".utf8).write(to: customSource.appending(path: "note.txt"))
        let result = await scanUntilSettled()
        #expect(result.moved == ["note.txt"])
        let movedContents = try String(contentsOf: customDestination.appending(path: "note.txt"), encoding: .utf8)
        #expect(movedContents == "hello")
    }

    @Test func rulesSurviveEncoding() throws {
        let rules = [
            ExclusionRule(condition: .fileExtension("zip")),
            ExclusionRule(condition: .largerThan(FileSize(amount: 1.5, unit: .gigabytes)))
        ]
        let data = try JSONEncoder().encode(rules)
        #expect(try JSONDecoder().decode([ExclusionRule].self, from: data) == rules)
    }
}
