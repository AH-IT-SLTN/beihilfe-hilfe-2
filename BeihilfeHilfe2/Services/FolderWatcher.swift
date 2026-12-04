import Foundation
import SwiftData

@MainActor
final class FolderWatcher {
    static let shared = FolderWatcher()

    let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()

    func scanWatchedFolder(in context: ModelContext) async throws -> [MedicalInvoice] {
        let settings = try bundleManager.settings(in: context)
        guard let bookmarkData = settings.watchedFolderBookmarkData else { return [] }

        var isStale = false
        let folderURL = try URL(
            resolvingBookmarkData: bookmarkData,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )

        // Access must be active before the folder is read or a fresh bookmark is created.
        let didStartAccess = folderURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess {
                folderURL.stopAccessingSecurityScopedResource()
            }
        }

        if isStale, let refreshedBookmark = try? folderURL.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            settings.watchedFolderBookmarkData = refreshedBookmark
            settings.updatedAt = Date()
            try context.save()
        }

        let existingFileNames = Set(
            try context.fetch(FetchDescriptor<MedicalInvoice>()).map(\.fileName)
        )

        let newURLs = DocumentImportService.supportedFileURLs(in: folderURL)
            .filter { !existingFileNames.contains($0.lastPathComponent) }

        return try await importService.importDocuments(
            from: newURLs,
            into: context,
            bundleManager: bundleManager
        )
    }
}
