import CoreTransferable
import Foundation
import GestureCore
import UniformTypeIdentifiers

enum BindingPresetFile {
    static let contentType = UTType.json
    static let maximumByteCount = 4 * 1024 * 1024

    static func read(from url: URL) throws(BindingPresetFailure) -> BindingPresetImport {
        let data: Data
        do {
            let handle = try FileHandle(forReadingFrom: url)
            defer {
                try? handle.close()
            }
            data = try handle.read(upToCount: maximumByteCount + 1) ?? Data()
        } catch {
            throw .unreadable
        }
        guard data.count <= maximumByteCount else {
            throw .tooLarge
        }
        do throws(GestureBindingPresetError) {
            let decoded = try GestureBindingPreset.decode(from: data)
            return BindingPresetImport(preset: decoded.preset, droppedEntryCount: decoded.droppedEntryCount)
        } catch {
            throw BindingPresetFailure(error)
        }
    }
}

struct BindingPresetExportFile: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: BindingPresetFile.contentType) { file in
            file.data
        }
    }
}
