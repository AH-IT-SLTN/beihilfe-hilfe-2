import Foundation

enum SharePreparationError: LocalizedError {
    case noFiles
    case copyFailed

    var errorDescription: String? {
        switch self {
        case .noFiles:
            "Keine Dateien zum Teilen gefunden."
        case .copyFailed:
            "Dateien konnten für den Export nicht vorbereitet werden."
        }
    }
}

struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
    let cleanupDirectory: URL?

    func cleanup() {
        guard let cleanupDirectory else { return }
        try? FileManager.default.removeItem(at: cleanupDirectory)
    }
}

@MainActor
final class SharePreparationService {
    func prepareBundleShare(for bundle: UploadBundle, importService: DocumentImportService) throws -> SharePayload {
        let sourceURLs = importService.fileURLs(for: bundle)
        guard !sourceURLs.isEmpty else {
            throw SharePreparationError.noFiles
        }

        let tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BeihilfeShare-\(bundle.transactionID)", isDirectory: true)

        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: tempDirectory.path) {
            try fileManager.removeItem(at: tempDirectory)
        }
        try fileManager.createDirectory(at: tempDirectory, withIntermediateDirectories: true)

        var exportedURLs: [URL] = []

        for sourceURL in sourceURLs {
            let didStartAccess = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if didStartAccess {
                    sourceURL.stopAccessingSecurityScopedResource()
                }
            }

            guard fileManager.fileExists(atPath: sourceURL.path) else { continue }

            let destinationURL = tempDirectory.appendingPathComponent(sourceURL.lastPathComponent)
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.copyItem(at: sourceURL, to: destinationURL)
            exportedURLs.append(destinationURL)
        }

        guard !exportedURLs.isEmpty else {
            throw SharePreparationError.copyFailed
        }

        let summary = """
        Beihilfe Hilfe 2.0 Upload
        Transaktions-ID: \(bundle.transactionID)
        Summe: \(CurrencyFormatter.string(from: bundle.totalAmount))
        Dokumente: \(bundle.invoices.count)
        """

        return SharePayload(
            items: [summary] + exportedURLs,
            cleanupDirectory: tempDirectory
        )
    }
}
