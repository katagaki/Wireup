import AppKit
import SwiftUI

final class SettingsTabViewController: NSTabViewController {

    func addPane<Content: View>(_ title: String, symbolName: String, @ViewBuilder content: () -> Content) {
        let hostingController = NSHostingController(rootView: content())
        hostingController.sizingOptions = .intrinsicContentSize
        hostingController.title = title
        let item = NSTabViewItem(viewController: hostingController)
        item.label = title
        item.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: title)
        addTabViewItem(item)
    }

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        guard let window = view.window, let pane = tabViewItem?.viewController else { return }
        resize(window, toFit: pane, animated: window.isVisible)
    }

    func resize(_ window: NSWindow, toFit pane: NSViewController, animated: Bool) {
        let size = pane.view.fittingSize
        guard size.width > 0, size.height > 0 else { return }
        let currentContent = window.contentRect(forFrameRect: window.frame)
        let targetContent = NSRect(
            x: currentContent.minX,
            y: currentContent.maxY - size.height,
            width: size.width,
            height: size.height
        )
        window.setFrame(window.frameRect(forContentRect: targetContent), display: true, animate: animated)
    }
}
