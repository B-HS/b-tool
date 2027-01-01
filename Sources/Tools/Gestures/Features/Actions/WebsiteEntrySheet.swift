import SwiftUI

enum WebsiteAddress {
    private static let schemeSeparator = "://"
    private static let defaultSchemePrefix = "http://"

    static func normalized(_ input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }
        return trimmed.contains(schemeSeparator) ? trimmed : defaultSchemePrefix + trimmed
    }
}

struct WebsiteEntrySheet: View {
    private static let sheetWidth: CGFloat = 380

    let onSave: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var address = ""

    var body: some View {
        DialogFrame("웹사이트 열기", width: Self.sheetWidth) {
            TextBox("주소", text: $address, placeholder: .verbatim("https://www.example.com"), size: .md, onSubmit: save)
                .padding(16)
        } footer: {
            Spacer(minLength: 0)
            Button("취소") { dismiss() }
                .buttonStyle(.box(size: .md))
                .keyboardShortcut(.cancelAction)
            Button("저장", action: save)
                .buttonStyle(.box(.strong, size: .md))
                .keyboardShortcut(.defaultAction)
                .disabled(WebsiteAddress.normalized(address) == nil)
        }
    }

    private func save() {
        guard let normalized = WebsiteAddress.normalized(address) else {
            return
        }
        onSave(normalized)
        dismiss()
    }
}
