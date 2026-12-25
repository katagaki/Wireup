import SwiftUI

struct ExclusionsSettingsPane: View {

    let controller: WireupController

    @State private var selection: Set<ExclusionRule.ID> = []
    @State private var editedRule: ExclusionRule?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Exclusions.Header \(Preferences.displayName(for: controller.sourceFolder))")
            VStack(spacing: 0) {
                list
                Divider()
                HStack(spacing: 0) {
                    barButton("Exclusions.Add", symbolName: "plus") {
                        editedRule = ExclusionRule(condition: .fileExtension(""))
                    }
                    Divider().frame(height: 14)
                    barButton("Exclusions.Remove", symbolName: "minus") { remove(selection) }
                        .disabled(selection.isEmpty)
                    Spacer()
                }
                .padding(.vertical, 2)
            }
            .background(.background)
            .clipShape(.rect(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
            Text("Exclusions.BuiltIn")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .sheet(item: $editedRule) { rule in
            ExclusionRuleEditor(rule: rule, onSave: save)
        }
    }

    private var list: some View {
        List(controller.rules, selection: $selection) { rule in
            Text(rule.summary)
        }
        .listStyle(.plain)
        .frame(height: 180)
        .overlay {
            if controller.rules.isEmpty {
                Text("Exclusions.Empty").foregroundStyle(.secondary)
            }
        }
        .onDeleteCommand { remove(selection) }
        .contextMenu(forSelectionType: ExclusionRule.ID.self) { ids in
            if ids.count == 1 {
                Button("Exclusions.Edit") { edit(ids) }
            }
            if !ids.isEmpty {
                Button("Exclusions.Remove", role: .destructive) { remove(ids) }
            }
        } primaryAction: { ids in
            edit(ids)
        }
    }

    private func barButton(
        _ title: LocalizedStringKey, symbolName: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbolName)
                .labelStyle(.iconOnly)
                .frame(width: 26, height: 22)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .help(title)
    }

    private func edit(_ ids: Set<ExclusionRule.ID>) {
        guard ids.count == 1 else { return }
        editedRule = controller.rules.first { ids.contains($0.id) }
    }

    private func remove(_ ids: Set<ExclusionRule.ID>) {
        controller.rules.removeAll { ids.contains($0.id) }
        selection.subtract(ids)
    }

    private func save(_ rule: ExclusionRule) {
        if let index = controller.rules.firstIndex(where: { $0.id == rule.id }) {
            controller.rules[index] = rule
        } else {
            controller.rules.append(rule)
        }
        selection = [rule.id]
    }
}

private extension ExclusionRule {

    var summary: String {
        switch condition {
        case .fileExtension(let fileExtension):
            String(localized: "Rule.FileType \(".\(fileExtension)")")
        case .nameContains(let text):
            String(localized: "Rule.NameContains \(text)")
        case .largerThan(let size):
            String(localized: "Rule.LargerThan \(size.description)")
        case .smallerThan(let size):
            String(localized: "Rule.SmallerThan \(size.description)")
        }
    }
}

private extension FileSize {

    var description: String {
        "\(amount.formatted()) \(unit.rawValue)"
    }
}
