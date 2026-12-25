import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct FolderPopUpButton: NSViewRepresentable {

    let url: URL
    let defaultURL: URL
    let onSelect: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url, defaultURL: defaultURL, onSelect: onSelect)
    }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.lineBreakMode = .byTruncatingMiddle
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        context.coordinator.button = button
        populate(button, coordinator: context.coordinator)
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.url = url
        context.coordinator.defaultURL = defaultURL
        context.coordinator.onSelect = onSelect
        populate(button, coordinator: context.coordinator)
    }

    private func populate(_ button: NSPopUpButton, coordinator: Coordinator) {
        let menu = NSMenu()
        let currentItem = menuItem(for: url, action: nil, target: nil)
        menu.addItem(currentItem)

        if url.standardizedFileURL != defaultURL.standardizedFileURL {
            menu.addItem(.separator())
            menu.addItem(menuItem(
                for: defaultURL,
                action: #selector(Coordinator.selectDefault(_:)),
                target: coordinator
            ))
        }

        menu.addItem(.separator())
        let otherItem = NSMenuItem(
            title: String(localized: "Settings.Folder.Other"),
            action: #selector(Coordinator.chooseOther(_:)),
            keyEquivalent: ""
        )
        otherItem.target = coordinator
        menu.addItem(otherItem)

        button.menu = menu
        button.selectItem(at: 0)
        button.toolTip = (url.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
    }

    private func menuItem(for folder: URL, action: Selector?, target: AnyObject?) -> NSMenuItem {
        let item = NSMenuItem(
            title: Preferences.displayName(for: folder),
            action: action,
            keyEquivalent: ""
        )
        item.target = target
        item.image = folderIcon(for: folder)
        item.toolTip = (folder.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
        return item
    }

    private func folderIcon(for folder: URL) -> NSImage {
        let path = folder.path(percentEncoded: false)
        let source = FileManager.default.fileExists(atPath: path)
            ? NSWorkspace.shared.icon(forFile: path)
            : NSWorkspace.shared.icon(for: .folder)
        let image = (source.copy() as? NSImage) ?? source
        image.size = NSSize(width: 16, height: 16)
        return image
    }

    @MainActor
    final class Coordinator: NSObject {
        var url: URL
        var defaultURL: URL
        var onSelect: (URL) -> Void
        weak var button: NSPopUpButton?

        init(url: URL, defaultURL: URL, onSelect: @escaping (URL) -> Void) {
            self.url = url
            self.defaultURL = defaultURL
            self.onSelect = onSelect
        }

        @objc func selectDefault(_ sender: Any?) {
            onSelect(defaultURL)
        }

        @objc func chooseOther(_ sender: Any?) {
            button?.selectItem(at: 0)
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.allowsMultipleSelection = false
            panel.canCreateDirectories = true
            let path = url.path(percentEncoded: false)
            if FileManager.default.fileExists(atPath: path) {
                panel.directoryURL = url
            }
            if let window = button?.window {
                panel.beginSheetModal(for: window) { [weak self] response in
                    guard response == .OK, let selected = panel.url else { return }
                    Task { @MainActor in
                        self?.onSelect(selected)
                    }
                }
            } else if panel.runModal() == .OK, let selected = panel.url {
                onSelect(selected)
            }
        }
    }
}
