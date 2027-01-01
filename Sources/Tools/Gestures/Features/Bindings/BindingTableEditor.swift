import GestureCore
import SwiftUI
import UniformTypeIdentifiers

struct CustomActionRequest<Gesture: BindingEditorGesture>: Identifiable {
    let id = UUID()
    let kind: CustomActionKind
    let gesture: Gesture
    let scope: BindingScope
}

struct BindingTableEditor<Gesture: BindingEditorGesture>: View {
    private enum FileRequest {
        case addApplication
        case action(CustomActionRequest<Gesture>)
    }

    private let sidebarWidth: CGFloat = 200

    @Binding var table: GestureBindingTable<Gesture>

    @State private var selectedScope: BindingScope? = .allApplications
    @State private var shortcutRequest: CustomActionRequest<Gesture>?
    @State private var websiteRequest: CustomActionRequest<Gesture>?
    @State private var fileRequest: FileRequest?
    @State private var isChoosingFile = false

    var body: some View {
        HStack(spacing: 0) {
            ApplicationScopeList(table: $table, selection: Binding { displayedScope } set: { selectedScope = $0 }) {
                fileRequest = .addApplication
                isChoosingFile = true
            }
            .frame(width: sidebarWidth)
            Hairline(isVertical: true)
            BindingList(table: $table, scope: displayedScope, onRequestCustomAction: handle)
        }
        .sheet(item: $shortcutRequest) { request in
            ShortcutRecorderSheet { shortcut in
                table.setAction(.keyboardShortcut(shortcut), for: request.gesture, in: request.scope)
            }
        }
        .sheet(item: $websiteRequest) { request in
            WebsiteEntrySheet { address in
                table.setAction(.openURL(address), for: request.gesture, in: request.scope)
            }
        }
        .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: allowedFileTypes) { result in
            guard let request = fileRequest, case .success(let url) = result else {
                return
            }
            fileRequest = nil
            choose(url, for: request)
        }
    }

    private var displayedScope: BindingScope {
        guard let selectedScope, table.contains(selectedScope) else {
            return .allApplications
        }
        return selectedScope
    }

    private var allowedFileTypes: [UTType] {
        guard case .action(let request) = fileRequest, request.kind == .openFile else {
            return [.application]
        }
        return [.item, .folder]
    }

    private func handle(_ request: CustomActionRequest<Gesture>) {
        switch request.kind {
        case .keyboardShortcut:
            shortcutRequest = request
        case .openWebsite:
            websiteRequest = request
        case .launchApplication, .openFile:
            fileRequest = .action(request)
            isChoosingFile = true
        }
    }

    private func choose(_ url: URL, for request: FileRequest) {
        switch request {
        case .addApplication:
            guard let application = ApplicationIdentity(applicationURL: url) else {
                return
            }
            table.addApplication(application)
            selectedScope = .application(bundleIdentifier: application.bundleIdentifier)
        case .action(let actionRequest) where actionRequest.kind == .launchApplication:
            guard let application = ApplicationIdentity(applicationURL: url) else {
                return
            }
            table.setAction(.launchApplication(application), for: actionRequest.gesture, in: actionRequest.scope)
        case .action(let actionRequest):
            table.setAction(.openFile(path: url.path(percentEncoded: false)), for: actionRequest.gesture, in: actionRequest.scope)
        }
    }
}
