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
        VStack(alignment: .leading, spacing: 14) {
            Text("웹사이트 열기")
                .font(.headline)
            TextField(text: $address, prompt: Text(verbatim: "http://www.example.com")) {
                Text("주소")
            }
            .labelsHidden()
            .onSubmit(save)
            HStack {
                Spacer()
                Button("취소", role: .cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("저장", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(WebsiteAddress.normalized(address) == nil)
            }
        }
        .padding(20)
        .frame(width: Self.sheetWidth)
    }

    private func save() {
        guard let normalized = WebsiteAddress.normalized(address) else {
            return
        }
        onSave(normalized)
        dismiss()
    }
}
