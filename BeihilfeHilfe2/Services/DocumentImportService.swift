import Foundation
import SwiftData

enum DocumentImportError: LocalizedError {
    case unsupportedType
    case bookmarkCreationFailed

    var errorDescription: String? {
        switch self {
        case .unsupportedType:
            "Dieser Dateityp wird nicht unterstützt. Bitte PDF oder Bild wählen."
        case .bookmarkCreationFailed:
            "Der Zugriff auf die Datei konnte nicht gespeichert werden."
        }
    }
}

@MainActor
final class DocumentImportService {
    private let supportedExtensions = ["pdf", "png", "jpg", "jpeg", "heic", "tif", "tiff"]

    func importDocuments(
        from urls: [URL],
        into context: ModelContext,
        bundleManager: UploadBundleManager
    ) async throws -> [MedicalInvoice] {
        var imported: [MedicalInvoice] = []

        for url in urls {
            guard supportedExtensions.contains(url.pathExtension.lowercased()) else {
                continue
            }

            let didStartAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didStartAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            let bookmarkData = try createBookmark(for: url)
            let copiedURL = try copyToAppStorage(sourceURL: url)

            let ocrText = try? await OCRService.shared.recognizeText(from: copiedURL)
            let amount = ocrText.flatMap { AmountExtractor.extractAmount(from: $0) }
            let provider = ocrText.flatMap { AmountExtractor.extractProvider(from: $0) }
            let invoiceDate = ocrText.flatMap { AmountExtractor.extractDate(from: $0) }

            let amountCents = amount.map { NSDecimalNumber(decimal: $0).multiplying(by: 100).intValue } ?? 0

            let invoice = MedicalInvoice(
                fileName: url.lastPathComponent,
                fileBookmarkData: bookmarkData,
                relativePath: copiedURL.lastPathComponent,
                amountCents: amountCents,
                ocrText: ocrText,
                providerName: provider,
                invoiceDate: invoiceDate,
                status: .pending
            )

            context.insert(invoice)
            imported.append(invoice)
        }

        try context.save()
        try bundleManager.createBundlesIfNeeded(in: context)

        return imported
    }

    func importFolder(
        folderURL: URL,
        into context: ModelContext,
        bundleManager: UploadBundleManager
    ) async throws -> [MedicalInvoice] {
        let didStartAccess = folderURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess {
                folderURL.stopAccessingSecurityScopedResource()
            }
        }

        let fileManager = FileManager.default
        let resourceKeys: [URLResourceKey] = [.isRegularFileKey, .contentTypeKey]
        guard let enumerator = fileManager.enumerator(
            at: folderURL,
            includingPropertiesForKeys: resourceKeys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var fileURLs: [URL] = []
        for case let fileURL as URL in enumerator {
            guard supportedExtensions.contains(fileURL.pathExtension.lowercased()) else { continue }
            fileURLs.append(fileURL)
        }

        return try await importDocuments(from: fileURLs, into: context, bundleManager: bundleManager)
    }

    func resolvedURL(for invoice: MedicalInvoice) -> URL? {
        if let relativePath = invoice.relativePath {
            let localURL = documentsDirectory.appendingPathComponent(relativePath)
            if FileManager.default.fileExists(atPath: localURL.path) {
                return localURL
            }
        }

        guard let bookmarkData = invoice.fileBookmarkData else { return nil }

        var isStale = false
        return try? URL(
            resolvingBookmarkData: bookmarkData,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
    }

    func fileURLs(for bundle: UploadBundle) -> [URL] {
        bundle.invoices.compactMap { resolvedURL(for: $0) }
    }

    private func createBookmark(for url: URL) throws -> Data {
        do {
            return try url.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
        } catch {
            throw DocumentImportError.bookmarkCreationFailed
        }
    }

    private func copyToAppStorage(sourceURL: URL) throws -> URL {
        let destinationURL = documentsDirectory.appendingPathComponent(sourceURL.lastPathComponent)
        let fileManager = FileManager.default

        if fileManager.fileExists(atPath: destinationURL.path) {
            let uniqueName = "\(UUID().uuidString)-\(sourceURL.lastPathComponent)"
            let uniqueURL = documentsDirectory.appendingPathComponent(uniqueName)
            try fileManager.copyItem(at: sourceURL, to: uniqueURL)
            return uniqueURL
        }

        try fileManager.copyItem(at: sourceURL, to: destinationURL)
        return destinationURL
    }

    private var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
}
