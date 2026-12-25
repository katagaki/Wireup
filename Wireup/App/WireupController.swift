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

    @ObservationIgnored private let downloads = URL.downloadsDirectory
    @ObservationIgnored private let mover: DownloadMover
    @ObservationIgnored private let startDate: Date
    @ObservationIgnored private let wakeUps = AsyncStream.makeStream(
        of: Void.self, bufferingPolicy: .bufferingNewest(1)
    )
    @ObservationIgnored private var watcher: FolderWatcher?
    @ObservationIgnored private var retry: Task<Void, Never>?

    init(startDate: Date) {
        self.startDate = startDate
        mover = DownloadMover(
            source: downloads,
            iCloudDrive: URL.libraryDirectory.appending(path: "Mobile Documents/com~apple~CloudDocs")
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
            let result = await mover.scan(rules: rules, addedSince: startDate)
            problem = isPaused ? nil : result.problem
            if result.problem != .downloadsUnavailable, watcher == nil {
                watch()
            }
            if result.isWaitingForFiles {
                wake(after: .seconds(2))
            } else if result.problem != nil || watcher == nil {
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
        watcher = FolderWatcher(folder: downloads) { [weak self] folderWasRemoved in
            Task { @MainActor in
                if folderWasRemoved { self?.watcher = nil }
                self?.wake()
            }
        }
        if watcher != nil { wake() }
    }
}
