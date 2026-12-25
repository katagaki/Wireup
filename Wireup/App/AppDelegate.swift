import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var controller: WireupController?
    private var statusMenuController: StatusMenuController?
    private var settingsWindowController: SettingsWindowController?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenuBuilder.build()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isFirstLaunch = Preferences.startDate == nil
        let startDate = Preferences.startDate ?? .now
        Preferences.startDate = startDate

        let controller = WireupController(startDate: startDate)
        self.controller = controller
        statusMenuController = StatusMenuController(controller: controller)
        Task { await controller.run() }

        if isFirstLaunch { showSettings(nil) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings(nil)
        return false
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    @objc func showSettings(_ sender: Any?) {
        guard let controller else { return }
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(controller: controller)
            settingsWindowController?.window?.center()
        }
        NSApp.activate()
        settingsWindowController?.showWindow(nil)
        settingsWindowController?.window?.makeKeyAndOrderFront(nil)
    }
}
