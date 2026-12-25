import AppKit
import SwiftUI

final class SettingsWindowController: NSWindowController {

    init(controller: WireupController) {
        let tabs = SettingsTabViewController()
        tabs.tabStyle = .toolbar
        tabs.canPropagateSelectedChildViewControllerTitle = true
        tabs.transitionOptions = [.allowUserInteraction]
        tabs.addPane(String(localized: "Settings.General"), symbolName: "gearshape") {
            GeneralSettingsPane(controller: controller)
        }
        tabs.addPane(String(localized: "Settings.Exclusions"), symbolName: "line.3.horizontal.decrease.circle") {
            ExclusionsSettingsPane(controller: controller)
        }
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.collectionBehavior.insert(.moveToActiveSpace)
        if let first = tabs.tabViewItems.first?.viewController {
            tabs.resize(window, toFit: first, animated: false)
        }
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
