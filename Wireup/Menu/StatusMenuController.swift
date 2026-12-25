import AppKit

@MainActor
final class StatusMenuController: NSObject {

    private let controller: WireupController
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "", action: #selector(togglePause), keyEquivalent: "")

    init(controller: WireupController) {
        self.controller = controller
        super.init()
        statusLine.isEnabled = false
        pauseItem.target = self

        let menu = NSMenu()
        menu.addItem(statusLine)
        menu.addItem(.separator())
        menu.addItem(pauseItem)
        menu.addItem(NSMenuItem(
            title: String(localized: "Menu.Settings"),
            action: #selector(AppDelegate.showSettings(_:)),
            keyEquivalent: ","
        ))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: String(localized: "Menu.Quit"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))
        statusItem.menu = menu
        update()
    }

    @objc private func togglePause() {
        controller.isPaused.toggle()
    }

    private func update() {
        let (iconName, status) = withObservationTracking {
            appearance
        } onChange: { [weak self] in
            Task { @MainActor in self?.update() }
        }
        statusLine.title = status
        pauseItem.title = controller.isPaused
            ? String(localized: "Menu.Resume")
            : String(localized: "Menu.Pause")
        let image = NSImage(named: iconName)
        image?.isTemplate = true
        image?.accessibilityDescription = "Wireup: \(status)"
        statusItem.button?.image = image
    }

    private var appearance: (iconName: String, status: String) {
        if controller.isPaused {
            return ("StatusIconPaused", String(localized: "Status.Paused"))
        }
        let sourceName = Preferences.displayName(for: controller.sourceFolder)
        let destinationName = Preferences.displayName(for: controller.destinationFolder)
        return switch controller.problem {
        case nil:
            ("StatusIconWatching", String(localized: "Status.Watching \(sourceName) \(destinationName)"))
        case .sourceUnavailable:
            ("StatusIconError", String(localized: "Status.SourceUnavailable \(sourceName)"))
        case .destinationUnavailable:
            ("StatusIconError", String(localized: "Status.DestinationUnavailable \(destinationName)"))
        case .sameFolder:
            ("StatusIconError", String(localized: "Status.SameFolder"))
        case .moveFailed(let name):
            ("StatusIconError", String(localized: "Status.MoveFailed \(name)"))
        }
    }
}
