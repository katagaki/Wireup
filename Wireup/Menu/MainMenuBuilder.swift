import AppKit

@MainActor
enum MainMenuBuilder {

    static func build() -> NSMenu {
        let mainMenu = NSMenu()
        for submenu in [applicationMenu(), editMenu(), windowMenu()] {
            let item = NSMenuItem()
            item.submenu = submenu
            mainMenu.addItem(item)
        }
        return mainMenu
    }

    private static func applicationMenu() -> NSMenu {
        let menu = NSMenu(title: "Wireup")
        menu.addItem(
            withTitle: String(localized: "Menu.About"),
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: ""
        )
        menu.addItem(.separator())
        menu.addItem(
            withTitle: String(localized: "Menu.Settings"),
            action: #selector(AppDelegate.showSettings(_:)), keyEquivalent: ","
        )
        menu.addItem(.separator())
        menu.addItem(
            withTitle: String(localized: "Menu.Quit"),
            action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"
        )
        return menu
    }

    private static func editMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Menu.Edit"))
        menu.addItem(withTitle: String(localized: "Menu.Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        menu.addItem(withTitle: String(localized: "Menu.Redo"), action: Selector(("redo:")), keyEquivalent: "Z")
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "Menu.Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        menu.addItem(withTitle: String(localized: "Menu.Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        menu.addItem(
            withTitle: String(localized: "Menu.Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v"
        )
        menu.addItem(
            withTitle: String(localized: "Menu.SelectAll"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"
        )
        return menu
    }

    private static func windowMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Menu.Window"))
        menu.addItem(
            withTitle: String(localized: "Menu.Close"),
            action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"
        )
        return menu
    }
}
