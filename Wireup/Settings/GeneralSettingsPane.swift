import ServiceManagement
import SwiftUI

struct GeneralSettingsPane: View {

    let controller: WireupController

    @State private var status = SMAppService.mainApp.status
    @State private var errorMessage: String?

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 12) {
            GridRow {
                Text("Settings.Source")
                    .gridColumnAlignment(.trailing)
                FolderPopUpButton(
                    url: controller.sourceFolder,
                    defaultURL: Preferences.defaultSourceFolder
                ) { url in
                    controller.sourceFolder = url
                }
                .frame(maxWidth: 260)
            }
            GridRow {
                Text("Settings.Destination")
                    .gridColumnAlignment(.trailing)
                VStack(alignment: .leading, spacing: 6) {
                    FolderPopUpButton(
                        url: controller.destinationFolder,
                        defaultURL: Preferences.defaultDestinationFolder
                    ) { url in
                        controller.destinationFolder = url
                    }
                    .frame(maxWidth: 260)
                    if isSameFolder {
                        Text("Status.SameFolder")
                            .font(.callout)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            GridRow {
                Text("Settings.Startup")
                    .gridColumnAlignment(.trailing)
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Settings.OpenAtLogin", isOn: opensAtLogin)
                    if status == .requiresApproval {
                        Text("Settings.OpenAtLogin.NeedsApproval")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Button("Settings.OpenLoginItems") {
                            SMAppService.openSystemSettingsLoginItems()
                        }
                    } else if let errorMessage {
                        Text(errorMessage)
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
    }

    private var isSameFolder: Bool {
        controller.sourceFolder.resolvingSymlinksInPath().standardizedFileURL
            == controller.destinationFolder.resolvingSymlinksInPath().standardizedFileURL
    }

    private var opensAtLogin: Binding<Bool> {
        Binding {
            status == .enabled || status == .requiresApproval
        } set: { isOn in
            do {
                errorMessage = nil
                if isOn {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            status = SMAppService.mainApp.status
        }
    }
}
