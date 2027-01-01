import GestureCore
import SwiftUI

struct BindingPresetButtons: View {
    @Environment(GestureModel.self) private var model
    @State private var isChoosingImportFile = false
    @State private var pendingImport: BindingPresetImport?
    @State private var isExporting = false
    @State private var exportFile: BindingPresetExportFile?
    @State private var failure: BindingPresetFailure?

    var body: some View {
        HStack(spacing: Metric.gap) {
            Button("프리셋 가져오기…") {
                isChoosingImportFile = true
            }
            .fileImporter(isPresented: $isChoosingImportFile, allowedContentTypes: [BindingPresetFile.contentType]) { result in
                guard case .success(let url) = result else {
                    return
                }
                read(url)
            }
            .alert("프리셋을 가져올까요?", isPresented: isPresented($pendingImport), presenting: pendingImport) { presetImport in
                Button("가져오기", role: .destructive) {
                    model.settings.bindingPreset = presetImport.preset
                }
                Button("취소", role: .cancel) {}
            } message: { presetImport in
                Text(verbatim: presetImport.confirmationMessage)
            }
            Button("프리셋 내보내기…") {
                export()
            }
            .disabled(model.settings.trackpadBindings.isEmpty && model.settings.characterBindings.isEmpty)
            .fileExporter(
                isPresented: $isExporting,
                item: exportFile,
                contentTypes: [BindingPresetFile.contentType],
                defaultFilename: String(localized: "b-tool 제스처 프리셋")
            ) { result in
                if case .failure(let error) = result {
                    failure = .exportFailed(reason: error.localizedDescription)
                }
            }
        }
        .buttonStyle(.box())
        .alert(isPresented: isPresented($failure), error: failure) { _ in
        } message: { failure in
            Text(verbatim: failure.failureReason ?? "")
        }
    }

    private func read(_ url: URL) {
        do throws(BindingPresetFailure) {
            pendingImport = try BindingPresetFile.read(from: url)
        } catch {
            failure = error
        }
    }

    private func export() {
        do {
            exportFile = BindingPresetExportFile(data: try model.settings.bindingPreset.encodedData())
            isExporting = true
        } catch {
            failure = .exportFailed(reason: error.localizedDescription)
        }
    }

    private func isPresented<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding {
            value.wrappedValue != nil
        } set: { isPresented in
            if !isPresented {
                value.wrappedValue = nil
            }
        }
    }
}
