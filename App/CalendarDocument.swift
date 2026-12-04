import CoreTransferable
import Foundation
import UniformTypeIdentifiers

struct CalendarDocument: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: UTType(filenameExtension: "ics") ?? .data) { document in
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = folder.appendingPathComponent("Shhdule.ics")
            try document.data.write(to: file, options: .atomic)
            return SentTransferredFile(file)
        }
    }
}
