import SwiftUI

struct ExclusionRuleEditor: View {

    private enum Kind: CaseIterable {
        case fileType, nameContains, largerThan, smallerThan

        var title: LocalizedStringKey {
            switch self {
            case .fileType: "Kind.FileType"
            case .nameContains: "Kind.NameContains"
            case .largerThan: "Kind.LargerThan"
            case .smallerThan: "Kind.SmallerThan"
            }
        }
    }

    let id: ExclusionRule.ID
    let onSave: (ExclusionRule) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var kind = Kind.fileType
    @State private var fileType = ""
    @State private var text = ""
    @State private var amount = "100"
    @State private var unit = FileSize.Unit.megabytes

    init(rule: ExclusionRule, onSave: @escaping (ExclusionRule) -> Void) {
        id = rule.id
        self.onSave = onSave
        switch rule.condition {
        case .fileExtension(let value):
            _fileType = State(initialValue: value)
        case .nameContains(let value):
            _kind = State(initialValue: .nameContains)
            _text = State(initialValue: value)
        case .largerThan(let size):
            _kind = State(initialValue: .largerThan)
            _amount = State(initialValue: Self.format(size.amount))
            _unit = State(initialValue: size.unit)
        case .smallerThan(let size):
            _kind = State(initialValue: .smallerThan)
            _amount = State(initialValue: Self.format(size.amount))
            _unit = State(initialValue: size.unit)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Picker("Editor.Condition", selection: $kind) {
                    ForEach(Kind.allCases, id: \.self) { Text($0.title) }
                }
                .labelsHidden()
                .fixedSize()
                switch kind {
                case .fileType:
                    TextField("Editor.FileType", text: $fileType, prompt: Text(verbatim: "zip"))
                case .nameContains:
                    TextField("Editor.Text", text: $text)
                case .largerThan, .smallerThan:
                    TextField("Editor.Size", text: $amount)
                    Picker("Editor.Unit", selection: $unit) {
                        ForEach(FileSize.Unit.allCases, id: \.self) { Text(verbatim: $0.rawValue) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
            HStack {
                Spacer()
                Button(role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(role: .confirm) { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(condition == nil)
            }
        }
        .textFieldStyle(.roundedBorder)
        .padding(20)
        .frame(width: 420)
    }

    private var condition: ExclusionRule.Condition? {
        switch kind {
        case .fileType:
            let value = fileType.trimmingCharacters(in: CharacterSet(charactersIn: "*.").union(.whitespaces))
            return value.isEmpty ? nil : .fileExtension(value.lowercased())
        case .nameContains:
            let value = text.trimmingCharacters(in: .whitespaces)
            return value.isEmpty ? nil : .nameContains(value)
        case .largerThan:
            return size.map { .largerThan($0) }
        case .smallerThan:
            return size.map { .smallerThan($0) }
        }
    }

    private var size: FileSize? {
        guard let value = try? Double(amount, format: .number),
              value > 0, value <= FileSize.maximumAmount else { return nil }
        return FileSize(amount: value, unit: unit)
    }

    private func save() {
        guard let condition else { return }
        onSave(ExclusionRule(id: id, condition: condition))
        dismiss()
    }

    private static func format(_ amount: Double) -> String {
        amount.formatted(.number.grouping(.never))
    }
}
