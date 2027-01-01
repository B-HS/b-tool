import SwiftUI
import UsageCore
import UsagePanel

enum AccountEditorMode: Identifiable {
    case add(ProviderID)
    case edit(ProviderAccount, AccountCredentials)

    var id: String {
        switch self {
        case .add(let provider): "add-\(provider.rawValue)"
        case .edit(let account, _): "edit-\(account.id)"
        }
    }
}

struct AccountEditorView: View {
    private static let width: CGFloat = 520
    private static let contentHeight: CGFloat = 380

    @ObservedObject private var state: AppState
    private let original: ProviderAccount?
    private let providerID: ProviderID
    @Environment(\.dismiss) private var dismiss
    @State private var label: String
    @State private var options: [String: String]
    @State private var credentials: AccountCredentials
    @State private var draftID = AccountID()
    @State private var isBusy = false
    @State private var testResult: AccountUsage?
    @State private var errorMessage: String?

    init(state: AppState, mode: AccountEditorMode) {
        self.state = state
        switch mode {
        case .add(let provider):
            original = nil
            providerID = provider
            _label = State(initialValue: "")
            _options = State(initialValue: [:])
            _credentials = State(initialValue: AccountCredentials())
        case .edit(let account, let saved):
            original = account
            providerID = account.providerID
            _label = State(initialValue: account.label)
            _options = State(initialValue: account.options)
            _credentials = State(initialValue: saved)
        }
    }

    var body: some View {
        DialogFrame(original == nil ? "\(providerName) 계정 추가" : "\(providerName) 계정 편집", width: Self.width) {
            ThinScroll {
                VStack(alignment: .leading, spacing: 16) {
                    if original == nil {
                        importButtons
                    }
                    field("이름", hint: "패널에 보일 이름입니다. 비우면 서비스 이름을 씁니다.") {
                        TextBox("이름", text: $label, placeholder: "예: 개인 계정", size: .md)
                    }
                    ForEach(descriptor?.visibleFields(for: draft) ?? []) { credentialField($0) }
                    result
                }
                .padding(16)
            }
            .frame(height: Self.contentHeight)
        } footer: {
            Button("연결 확인", action: test).buttonStyle(.box(.ghost, size: .md)).disabled(isBusy)
            if isBusy {
                ProgressView().controlSize(.small)
            }
            Spacer(minLength: 0)
            Button("취소") { dismiss() }
                .buttonStyle(.box(size: .md))
                .keyboardShortcut(.cancelAction)
            Button(original == nil ? "추가" : "저장", action: save)
                .buttonStyle(.box(.strong, size: .md))
                .keyboardShortcut(.defaultAction)
                .disabled(isBusy)
        }
    }

    private var descriptor: ProviderDescriptor? {
        state.providerDescriptor(for: providerID)
    }

    private var providerName: String {
        descriptor?.displayName ?? providerID.rawValue
    }

    private var draft: ProviderAccount {
        ProviderAccount(
            id: original?.id ?? draftID,
            providerID: providerID,
            label: label,
            options: options,
            isEnabled: original?.isEnabled ?? true,
            createdAt: original?.createdAt ?? .now
        )
    }

    private func field(
        _ title: LocalizedStringResource,
        hint: LocalizedStringResource? = nil,
        @ViewBuilder control: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).text(.label, .medium).foregroundStyle(.ink)
            control()
            if let hint {
                Text(hint).text(.note).foregroundStyle(.mutedInk).paragraph()
            }
        }
    }

    @ViewBuilder
    private var importButtons: some View {
        let sources = state.autoImportSources(for: providerID)
        if !sources.isEmpty {
            ForEach(sources) { source in
                field("이 Mac 에서 가져오기", hint: source.detail.map(LocalizedStringResource.verbatim)) {
                    Button { runImport(source) } label: { Text(verbatim: source.title) }
                        .buttonStyle(.box(size: .md))
                        .disabled(isBusy)
                }
            }
        }
    }

    private func credentialField(_ spec: CredentialFieldSpec) -> some View {
        let defaultHint = spec.kind == .filePath ? spec.defaultValue.map { String(localized: "기본값: \($0)") } : nil
        let hint = [spec.help, defaultHint].compactMap(\.self).filter { !$0.isEmpty }.joined(separator: " ")
        return field(.verbatim(spec.title), hint: hint.isEmpty ? nil : .verbatim(hint)) {
            switch spec.kind {
            case .choice(let choices):
                Segments(.verbatim(spec.title), selection: option(spec.id, fallback: choices.first?.value), choices: choices.map {
                    Choice($0.value, .verbatim($0.title))
                })
            case .secret:
                TextBox(
                    .verbatim(spec.title),
                    text: Binding { credentials[spec.id] ?? "" } set: { credentials[spec.id] = $0 },
                    placeholder: spec.placeholder.map(LocalizedStringResource.verbatim),
                    isSecret: true,
                    size: .md
                )
            case .text, .filePath:
                TextBox(
                    .verbatim(spec.title),
                    text: option(spec.id, fallback: nil),
                    placeholder: spec.placeholder.map(LocalizedStringResource.verbatim),
                    size: .md
                )
            }
        }
    }

    private func option(_ id: String, fallback: String?) -> Binding<String> {
        Binding {
            let value = options[id] ?? ""
            return value.isEmpty && fallback != nil ? descriptor?.defaultValue(forField: id) ?? fallback ?? "" : value
        } set: { value in
            options[id] = value
            testResult = nil
        }
    }

    @ViewBuilder
    private var result: some View {
        if let errorMessage {
            StatusText(.failure, .verbatim(errorMessage))
        } else if let failure = testResult?.failure {
            StatusText(.failure, .verbatim(failure.message))
        } else if let snapshot = testResult?.snapshot {
            let plan = snapshot.planName.map { " · \($0)" } ?? ""
            StatusText(.success, "연결되었습니다\(plan)")
        }
    }

    private func perform(_ work: @escaping @MainActor () async throws -> Void) {
        isBusy = true
        errorMessage = nil
        testResult = nil
        Task {
            do {
                try await work()
            } catch {
                errorMessage = userMessage(error)
            }
            isBusy = false
        }
    }

    private func runImport(_ source: AutoImportSource) {
        perform {
            let imported = try await state.importAccounts(providerID: providerID, sourceID: source.id)
            guard let first = imported.first else {
                errorMessage = String(localized: "새로 더할 계정이 없습니다.")
                return
            }
            guard imported.count == 1 else {
                _ = try state.addImportedAccounts(providerID: providerID, imported: imported)
                dismiss()
                return
            }
            label = first.suggestedLabel
            options = first.options
            credentials = first.credentials
        }
    }

    private func test() {
        perform {
            let result = await state.testConnection(account: draft, credentials: credentials)
            testResult = result.usage
            result.updatedCredentials.map { credentials = $0 }
        }
    }

    private func save() {
        do {
            if let original {
                try state.updateAccount(original, label: label, options: options, credentials: credentials)
            } else {
                try state.addAccount(providerID: providerID, label: label, options: options, credentials: credentials)
            }
            dismiss()
        } catch {
            errorMessage = userMessage(error)
        }
    }
}
