import Foundation
import SwiftData
import UIKit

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

            if let invoice = try await createInvoice(
                fileName: url.lastPathComponent,
                fileURL: copiedURL,
                bookmarkData: bookmarkData,
                relativePath: copiedURL.lastPathComponent,
                in: context
            ) {
                imported.append(invoice)
            }
        }

        try context.save()
        try bundleManager.createBundlesIfNeeded(in: context)

        return imported
    }

    func importImages(
        _ images: [UIImage],
        into context: ModelContext,
        bundleManager: UploadBundleManager,
        prefix: String = "scan"
    ) async throws -> [MedicalInvoice] {
        var imported: [MedicalInvoice] = []

        for (index, image) in images.enumerated() {
            let timestamp = ISO8601DateFormatter().string(from: Date())
            let fileName = images.count > 1
                ? "\(prefix)-\(timestamp)-\(index + 1).jpg"
                : "\(prefix)-\(timestamp).jpg"

            let savedURL = try saveImageToAppStorage(image, fileName: fileName)

            if let invoice = try await createInvoice(
                fileName: fileName,
                fileURL: savedURL,
                bookmarkData: nil,
                relativePath: savedURL.lastPathComponent,
                in: context
            ) {
                imported.append(invoice)
            }
        }

        try context.save()
        try bundleManager.createBundlesIfNeeded(in: context)

        return imported
    }

    func importImage(
        _ image: UIImage,
        into context: ModelContext,
        bundleManager: UploadBundleManager,
        prefix: String = "scan"
    ) async throws -> MedicalInvoice? {
        try await importImages([image], into: context, bundleManager: bundleManager, prefix: prefix).first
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
        for case let fileURL as URL in enumerator.allObjects {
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

    private func createInvoice(
        fileName: String,
        fileURL: URL,
        bookmarkData: Data?,
        relativePath: String,
        in context: ModelContext
    ) async throws -> MedicalInvoice? {
        let ocrText = try? await OCRService.shared.recognizeText(from: fileURL)
        let amount = ocrText.flatMap { AmountExtractor.extractAmount(from: $0) }
        let provider = ocrText.flatMap { AmountExtractor.extractProvider(from: $0) }
        let invoiceDate = ocrText.flatMap { AmountExtractor.extractDate(from: $0) }

        let amountCents = amount.map { NSDecimalNumber(decimal: $0).multiplying(by: 100).intValue } ?? 0

        let invoice = MedicalInvoice(
            fileName: fileName,
            fileBookmarkData: bookmarkData,
            relativePath: relativePath,
            amountCents: amountCents,
            ocrText: ocrText,
            providerName: provider,
            invoiceDate: invoiceDate,
            status: .pending
        )

        context.insert(invoice)
        return invoice
    }

    private func saveImageToAppStorage(_ image: UIImage, fileName: String) throws -> URL {
        guard let data = image.jpegData(compressionQuality: 0.92) else {
            throw DocumentImportError.unsupportedType
        }

        let destinationURL = documentsDirectory.appendingPathComponent(fileName)
        try data.write(to: destinationURL, options: .atomic)
        return destinationURL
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
