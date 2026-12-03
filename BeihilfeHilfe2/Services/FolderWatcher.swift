import Foundation
import SwiftData

@MainActor
final class FolderWatcher {
    static let shared = FolderWatcher()

    private let importService = DocumentImportService()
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

        if isStale {
            let refreshedBookmark = try folderURL.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            settings.watchedFolderBookmarkData = refreshedBookmark
            settings.updatedAt = Date()
            try context.save()
        }

        let existingFileNames = Set(
            try context.fetch(FetchDescriptor<MedicalInvoice>()).map(\.fileName)
        )

        let didStartAccess = folderURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess {
                folderURL.stopAccessingSecurityScopedResource()
            }
        }

        let fileManager = FileManager.default
        let supportedExtensions = ["pdf", "png", "jpg", "jpeg", "heic", "tif", "tiff"]
        guard let enumerator = fileManager.enumerator(
            at: folderURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var newURLs: [URL] = []
        for case let fileURL as URL in enumerator.allObjects {
            guard supportedExtensions.contains(fileURL.pathExtension.lowercased()) else { continue }
            guard !existingFileNames.contains(fileURL.lastPathComponent) else { continue }
            newURLs.append(fileURL)
        }

        return try await importService.importDocuments(
            from: newURLs,
            into: context,
            bundleManager: bundleManager
        )
    }
}
