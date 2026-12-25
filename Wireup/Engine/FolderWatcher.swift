import CoreServices
import Foundation

final class FolderWatcher {

    private final class Context: Sendable {
        let folderPath: String
        let onChange: @Sendable (_ folderWasRemoved: Bool) -> Void

        init(folderPath: String, onChange: @escaping @Sendable (_ folderWasRemoved: Bool) -> Void) {
            self.folderPath = folderPath
            self.onChange = onChange
        }
    }

    private let stream: FSEventStreamRef

    init?(folder: URL, onChange: @escaping @Sendable (_ folderWasRemoved: Bool) -> Void) {
        let folderPath = folder.resolvingSymlinksInPath().path
        guard access(folderPath, R_OK) == 0 else { return nil }

        let contextBox = Context(folderPath: folderPath, onChange: onChange)
        let retained = Unmanaged.passRetained(contextBox).toOpaque()
        var context = FSEventStreamContext(
            version: 0,
            info: retained,
            retain: nil,
            release: { info in
                guard let info else { return }
                Unmanaged<Context>.fromOpaque(info).release()
            },
            copyDescription: nil
        )

        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagWatchRoot
        )
        guard let stream = FSEventStreamCreate(
            nil,
            Self.callback,
            &context,
            [folderPath] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            1.0,
            flags
        ) else {
            Unmanaged<Context>.fromOpaque(retained).release()
            return nil
        }

        FSEventStreamSetDispatchQueue(stream, DispatchQueue(label: "com.tsubuzaki.WireUp.watcher", qos: .utility))
        guard FSEventStreamStart(stream) else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            return nil
        }
        self.stream = stream
    }

    deinit {
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }

    private static let callback: FSEventStreamCallback = { _, info, count, pathsPointer, flagsPointer, _ in
        guard let info else { return }
        let context = Unmanaged<Context>.fromOpaque(info).takeUnretainedValue()
        let paths = pathsPointer.assumingMemoryBound(to: UnsafePointer<CChar>.self)
        let rootChanged = FSEventStreamEventFlags(kFSEventStreamEventFlagRootChanged)

        var relevant = false
        for index in 0..<count {
            if flagsPointer[index] & rootChanged != 0 {
                context.onChange(true)
                return
            }
            let path = String(cString: paths[index])
            if path == context.folderPath || (path as NSString).deletingLastPathComponent == context.folderPath {
                relevant = true
            }
        }
        if relevant {
            context.onChange(false)
        }
    }
}
