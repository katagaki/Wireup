import Foundation
import Observation

@MainActor
@Observable
final class WireupController {

    private(set) var problem: DownloadMover.Problem?

    var isPaused: Bool {
        didSet {
            Preferences.isPaused = isPaused
            wake()
        }
    }

    var rules: [ExclusionRule] {
        didSet {
            Preferences.saveRules(rules)
            wake()
        }
    }

    var sourceFolder: URL {
        didSet {
            guard sourceFolder.standardizedFileURL != oldValue.standardizedFileURL else { return }
            Preferences.sourceFolder = sourceFolder
            startDate = .now
            Preferences.startDate = startDate
            watcher = nil
            wake()
        }
    }

    var destinationFolder: URL {
        didSet {
            guard destinationFolder.standardizedFileURL != oldValue.standardizedFileURL else { return }
            Preferences.destinationFolder = destinationFolder
            wake()
        }
    }

    @ObservationIgnored private let mover: DownloadMover
    @ObservationIgnored private var startDate: Date
    @ObservationIgnored private let wakeUps = AsyncStream.makeStream(
        of: Void.self, bufferingPolicy: .bufferingNewest(1)
    )
    @ObservationIgnored private var watcher: FolderWatcher?
    @ObservationIgnored private var retry: Task<Void, Never>?

    init(startDate: Date) {
        self.startDate = startDate
        let source = Preferences.sourceFolder
        let destination = Preferences.destinationFolder
        self.sourceFolder = source
        self.destinationFolder = destination
        mover = DownloadMover(
            source: source,
            destination: destination,
            createDestinationIfParentExists: destination.standardizedFileURL
                == Preferences.defaultDestinationFolder.standardizedFileURL
        )
        do {
            rules = try Preferences.loadRules()
            isPaused = Preferences.isPaused
        } catch {
            // Without the saved rules, excluded files would be moved.
            NSLog("Could not read exclusion rules: %@", error as NSError)
            rules = []
            isPaused = true
        }
    }

    func run() async {
        wake()
        for await _ in wakeUps.stream {
            retry?.cancel()
            guard !isPaused else {
                problem = nil
                continue
            }
            let isDefaultDestination = destinationFolder.standardizedFileURL
                == Preferences.defaultDestinationFolder.standardizedFileURL
            await mover.configure(
                source: sourceFolder,
                destination: destinationFolder,
                createDestinationIfParentExists: isDefaultDestination
            )
            let result = await mover.scan(rules: rules, addedSince: startDate)
            problem = isPaused ? nil : result.problem
            if result.problem != .sourceUnavailable, result.problem != .sameFolder, watcher == nil {
                watch()
            }
            if result.isWaitingForFiles {
                wake(after: .seconds(2))
            } else if (result.problem != nil && result.problem != .sameFolder)
                || (result.problem == nil && watcher == nil) {
                wake(after: .seconds(30))
            }
        }
    }

    private func wake() {
        wakeUps.continuation.yield()
    }

    private func wake(after delay: Duration) {
        retry = Task { [weak self] in
            guard (try? await Task.sleep(for: delay)) != nil else { return }
            self?.wake()
        }
    }

    private func watch() {
        watcher = FolderWatcher(folder: sourceFolder) { [weak self] folderWasRemoved in
            Task { @MainActor in
                if folderWasRemoved { self?.watcher = nil }
                self?.wake()
            }
        }
        if watcher != nil { wake() }
    }
}
