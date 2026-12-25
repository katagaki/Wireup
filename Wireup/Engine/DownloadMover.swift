import Foundation

actor DownloadMover {

    enum Problem: Equatable, Sendable {
        case sourceUnavailable
        case destinationUnavailable
        case sameFolder
        case moveFailed(String)
    }

    struct ScanResult: Equatable, Sendable {
        var moved: [String] = []
        var isWaitingForFiles = false
        var problem: Problem?
    }

    private struct Snapshot {
        let size: Int64
        let modified: Date?
        let since: Date

        func matches(_ other: Snapshot) -> Bool {
            size == other.size && modified == other.modified
        }
    }

    private static let resourceKeys: Set<URLResourceKey> = [
        .isRegularFileKey, .fileSizeKey, .contentModificationDateKey, .addedToDirectoryDateKey
    ]

    private var source: URL
    private var destination: URL
    private var createDestinationIfParentExists: Bool
    private let settleTime: TimeInterval
    private let queue = DispatchSerialQueue(label: "com.tsubuzaki.WireUp.mover", qos: .utility)
    private var snapshots: [String: Snapshot] = [:]

    // File coordination and privacy prompts block, so keep them off the shared pool.
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    init(
        source: URL,
        destination: URL,
        createDestinationIfParentExists: Bool = false,
        settleTime: TimeInterval = 5
    ) {
        self.source = source
        self.destination = destination
        self.createDestinationIfParentExists = createDestinationIfParentExists
        self.settleTime = settleTime
    }

    func configure(source: URL, destination: URL, createDestinationIfParentExists: Bool) {
        if source.standardizedFileURL != self.source.standardizedFileURL {
            snapshots.removeAll()
        }
        self.source = source
        self.destination = destination
        self.createDestinationIfParentExists = createDestinationIfParentExists
    }

    func scan(rules: [ExclusionRule], addedSince start: Date, now: Date = .now) -> ScanResult {
        var result = ScanResult()

        if isSameFolder {
            result.problem = .sameFolder
            return result
        }

        let files: [URL]
        do {
            files = try FileManager.default.contentsOfDirectory(
                at: source,
                includingPropertiesForKeys: Array(Self.resourceKeys),
                options: .skipsHiddenFiles
            )
        } catch {
            result.problem = .sourceUnavailable
            return result
        }

        var current: [String: Snapshot] = [:]
        var ready: [URL] = []
        for file in files {
            let name = file.lastPathComponent
            guard let snapshot = snapshot(of: file, rules: rules, addedSince: start, now: now) else { continue }
            let previous = snapshots[name]
            let settled = previous.flatMap { $0.matches(snapshot) ? $0 : nil } ?? snapshot
            current[name] = settled
            if now.timeIntervalSince(settled.since) >= settleTime {
                ready.append(file)
            } else {
                result.isWaitingForFiles = true
            }
        }
        snapshots = current

        guard !current.isEmpty else { return result }
        guard let folder = destinationFolder() else {
            result.problem = .destinationUnavailable
            return result
        }

        for file in ready {
            let name = file.lastPathComponent
            do {
                try move(file, into: folder)
                snapshots[name] = nil
                result.moved.append(name)
            } catch {
                NSLog("Could not move a download: %@", error as NSError)
                result.problem = .moveFailed(name)
            }
        }
        return result
    }

    private var isSameFolder: Bool {
        destination.resolvingSymlinksInPath().standardizedFileURL
            == source.resolvingSymlinksInPath().standardizedFileURL
    }

    private func snapshot(of file: URL, rules: [ExclusionRule], addedSince start: Date, now: Date) -> Snapshot? {
        guard let values = try? file.resourceValues(forKeys: Self.resourceKeys),
              values.isRegularFile == true,
              let size = values.fileSize.map(Int64.init),
              let added = values.addedToDirectoryDate, added >= start else { return nil }
        let name = file.lastPathComponent
        guard !BuiltInExclusions.excludes(name: name, size: size),
              !rules.contains(where: { $0.excludes(name: name, size: size) }) else { return nil }
        return Snapshot(size: size, modified: values.contentModificationDate, since: now)
    }

    private func destinationFolder() -> URL? {
        guard !isSameFolder else { return nil }
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: destination.path, isDirectory: &isDirectory) {
            return isDirectory.boolValue ? destination : nil
        }
        guard createDestinationIfParentExists else { return nil }
        let parent = destination.deletingLastPathComponent()
        guard FileManager.default.fileExists(atPath: parent.path, isDirectory: &isDirectory),
              isDirectory.boolValue else { return nil }
        do {
            try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: false)
        } catch {
            return nil
        }
        return isSameFolder ? nil : destination
    }

    private func move(_ file: URL, into folder: URL) throws {
        let coordinator = NSFileCoordinator()
        let target = availableURL(for: file.lastPathComponent, in: folder)
        var coordinationError: NSError?
        var moveError: Error?
        coordinator.coordinate(
            writingItemAt: file, options: .forMoving,
            writingItemAt: target, options: [],
            error: &coordinationError
        ) { source, destination in
            do {
                try FileManager.default.moveItem(at: source, to: destination)
                coordinator.item(at: source, didMoveTo: destination)
            } catch {
                moveError = error
            }
        }
        if let error = coordinationError ?? moveError { throw error }
    }

    private func availableURL(for name: String, in folder: URL) -> URL {
        let base = (name as NSString).deletingPathExtension
        let fileExtension = (name as NSString).pathExtension
        var candidate = folder.appending(path: name, directoryHint: .notDirectory)
        var number = 2
        while (try? candidate.checkResourceIsReachable()) == true {
            let numbered = fileExtension.isEmpty ? "\(base) \(number)" : "\(base) \(number).\(fileExtension)"
            candidate = folder.appending(path: numbered, directoryHint: .notDirectory)
            number += 1
        }
        return candidate
    }
}
