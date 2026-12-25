import ServiceManagement
import SwiftUI

struct GeneralSettingsPane: View {

    @State private var status = SMAppService.mainApp.status
    @State private var errorMessage: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("Settings.Startup")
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
        .frame(width: 480, height: 120)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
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
