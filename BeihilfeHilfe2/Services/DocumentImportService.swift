import CryptoKit
import Foundation
import SwiftData
import UIKit

enum DocumentImportError: LocalizedError {
    case unsupportedType
    case bookmarkCreationFailed
    case nothingImported(failedFiles: [String])

    var errorDescription: String? {
        switch self {
        case .unsupportedType:
            "Dieser Dateityp wird nicht unterstützt. Bitte PDF oder Bild wählen."
        case .bookmarkCreationFailed:
            "Der Zugriff auf die Datei konnte nicht gespeichert werden."
        case .nothingImported(let failedFiles):
            "Keine Datei konnte geöffnet werden:\n" + failedFiles.joined(separator: "\n")
        }
    }
}

/// Outcome of the most recent import, so views can report skipped duplicates and unreadable files.
struct ImportReport {
    var imported: [MedicalInvoice] = []
    var skippedDuplicates: [String] = []
    var failedFiles: [String] = []

    /// A user-facing note, or nil when everything was imported without issues.
    var summaryMessage: String? {
        var parts: [String] = []
        if !skippedDuplicates.isEmpty {
            parts.append("\(skippedDuplicates.count) Duplikat(e) übersprungen:\n" + skippedDuplicates.joined(separator: "\n"))
        }
        if !failedFiles.isEmpty {
            parts.append("\(failedFiles.count) Datei(en) konnten nicht geöffnet werden:\n" + failedFiles.joined(separator: "\n"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
    }
}

@MainActor
final class DocumentImportService {
    static let supportedExtensions = ["pdf", "png", "jpg", "jpeg", "heic", "tif", "tiff"]

    /// Details of the last import call (duplicates, failures).
    private(set) var lastReport = ImportReport()

    func importDocuments(
        from urls: [URL],
        into context: ModelContext,
        bundleManager: UploadBundleManager
    ) async throws -> [MedicalInvoice] {
        var report = ImportReport()
        var knownHashes = try existingContentHashes(in: context)

        for url in urls {
            guard Self.supportedExtensions.contains(url.pathExtension.lowercased()) else {
                continue
            }

            let didStartAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didStartAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                // The bookmark is only a fallback; the copied file is what the app uses.
                let bookmarkData = try? createBookmark(for: url)
                let copiedURL = try copyToAppStorage(sourceURL: url)
                let hash = try Self.contentHash(of: copiedURL)

                if let existingName = knownHashes[hash] {
                    try? FileManager.default.removeItem(at: copiedURL)
                    report.skippedDuplicates.append("\(url.lastPathComponent) (bereits vorhanden als \(existingName))")
                    continue
                }
                knownHashes[hash] = url.lastPathComponent

                let invoice = await createInvoice(
                    fileName: url.lastPathComponent,
                    fileURL: copiedURL,
                    bookmarkData: bookmarkData,
                    relativePath: copiedURL.lastPathComponent,
                    contentHash: hash,
                    in: context
                )
                report.imported.append(invoice)
            } catch {
                report.failedFiles.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }

        lastReport = report

        try context.save()
        try bundleManager.createBundlesIfNeeded(in: context)

        if report.imported.isEmpty, !report.failedFiles.isEmpty {
            throw DocumentImportError.nothingImported(failedFiles: report.failedFiles)
        }

        return report.imported
    }

    func importImages(
        _ images: [UIImage],
        into context: ModelContext,
        bundleManager: UploadBundleManager,
        prefix: String = "scan"
    ) async throws -> [MedicalInvoice] {
        var report = ImportReport()
        var knownHashes = try existingContentHashes(in: context)

        for (index, image) in images.enumerated() {
            let timestamp = ISO8601DateFormatter().string(from: Date())
            let fileName = images.count > 1
                ? "\(prefix)-\(timestamp)-\(index + 1).jpg"
                : "\(prefix)-\(timestamp).jpg"

            let savedURL = try saveImageToAppStorage(image, fileName: fileName)
            let hash = try Self.contentHash(of: savedURL)

            if let existingName = knownHashes[hash] {
                try? FileManager.default.removeItem(at: savedURL)
                report.skippedDuplicates.append("bereits vorhanden als \(existingName)")
                continue
            }
            knownHashes[hash] = fileName

            let invoice = await createInvoice(
                fileName: fileName,
                fileURL: savedURL,
                bookmarkData: nil,
                relativePath: savedURL.lastPathComponent,
                contentHash: hash,
                in: context
            )
            report.imported.append(invoice)
        }

        lastReport = report

        try context.save()
        try bundleManager.createBundlesIfNeeded(in: context)

        return report.imported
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

        let fileURLs = Self.supportedFileURLs(in: folderURL)
        return try await importDocuments(from: fileURLs, into: context, bundleManager: bundleManager)
    }

    /// Lists importable files in a folder. iCloud files that are not downloaded yet appear as
    /// hidden `.Name.pdf.icloud` placeholders; they are mapped to their real URL so the
    /// coordinated read in `copyToAppStorage` downloads them.
    /// The caller must hold security-scoped access to `folderURL`.
    static func supportedFileURLs(in folderURL: URL) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: folderURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsPackageDescendants]
        ) else {
            return []
        }

        var fileURLs: [URL] = []
        for case let fileURL as URL in enumerator.allObjects {
            var name = fileURL.lastPathComponent
            var url = fileURL

            if name.hasPrefix("."), name.hasSuffix(".icloud") {
                name = String(name.dropFirst().dropLast(".icloud".count))
                url = fileURL.deletingLastPathComponent().appendingPathComponent(name)
                try? FileManager.default.startDownloadingUbiquitousItem(at: url)
            } else if name.hasPrefix(".") {
                continue
            }

            guard supportedExtensions.contains(url.pathExtension.lowercased()) else { continue }
            fileURLs.append(url)
        }
        return fileURLs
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

    /// Removes the app's own copy of the invoice file, if any.
    func deleteStoredFile(for invoice: MedicalInvoice) {
        guard let relativePath = invoice.relativePath else { return }
        let localURL = documentsDirectory.appendingPathComponent(relativePath)
        try? FileManager.default.removeItem(at: localURL)
    }

    static func contentHash(of url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Hashes of all stored invoices mapped to their display name. Invoices imported before
    /// hashing existed get their hash backfilled.
    private func existingContentHashes(in context: ModelContext) throws -> [String: String] {
        let invoices = try context.fetch(FetchDescriptor<MedicalInvoice>())
        var hashes: [String: String] = [:]

        for invoice in invoices {
            if invoice.contentHash == nil,
               let url = resolvedURL(for: invoice),
               let hash = try? Self.contentHash(of: url) {
                invoice.contentHash = hash
            }
            if let hash = invoice.contentHash {
                hashes[hash] = invoice.providerName ?? invoice.fileName
            }
        }
        return hashes
    }

    private func createInvoice(
        fileName: String,
        fileURL: URL,
        bookmarkData: Data?,
        relativePath: String,
        contentHash: String,
        in context: ModelContext
    ) async -> MedicalInvoice {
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
            contentHash: contentHash,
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
        var destinationURL = documentsDirectory.appendingPathComponent(sourceURL.lastPathComponent)
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            destinationURL = documentsDirectory.appendingPathComponent("\(UUID().uuidString)-\(sourceURL.lastPathComponent)")
        }

        // Files from the Files app (iCloud Drive, other providers) must be read through a
        // file coordinator; it also downloads files that are only stored in the cloud.
        var coordinatorError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: sourceURL, options: [.withoutChanges], error: &coordinatorError) { readableURL in
            do {
                try FileManager.default.copyItem(at: readableURL, to: destinationURL)
            } catch {
                copyError = error
            }
        }

        if let error = coordinatorError ?? copyError {
            throw error
        }
        return destinationURL
    }

    private var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
}
