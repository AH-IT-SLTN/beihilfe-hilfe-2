import Foundation
import SwiftData

/// Imports shared receipts whenever the app becomes active, from two places:
/// - the "Eingang" folder in the app's Documents directory, visible in the Files app under
///   "Auf meinem iPhone → Beihilfe Hilfe 2.0" (filled via "In Dateien sichern"), and
/// - the shared App Group inbox filled by the share extension, one subfolder per shared item.
@MainActor
final class InboxService {
    static let shared = InboxService()

    nonisolated static let folderName = "Eingang"
    nonisolated static let rejectedFolderName = "Nicht importiert"
    /// Must match `ShareViewController.appGroupIdentifier` in the share extension.
    nonisolated static let appGroupIdentifier = "group.de.beihilfehilfe2.app"

    struct Result {
        var importedCount = 0
        var duplicates: [String] = []
        var rejected: [String] = []

        var message: String? {
            var parts: [String] = []
            if importedCount > 0 {
                parts.append("\(importedCount) geteilte(r) Beleg(e) importiert.")
            }
            if !duplicates.isEmpty {
                parts.append("\(duplicates.count) Duplikat(e) übersprungen und entfernt:\n" + duplicates.joined(separator: "\n"))
            }
            if !rejected.isEmpty {
                parts.append("\(rejected.count) Datei(en) konnten nicht importiert werden und liegen jetzt in „\(InboxService.folderName)/\(InboxService.rejectedFolderName)“:\n" + rejected.joined(separator: "\n"))
            }
            return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
        }
    }

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()
    private var isRunning = false

    var inboxURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Self.folderName, isDirectory: true)
    }

    /// Inbox the share extension writes to; nil if the App Group is not available.
    private var sharedInboxURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupIdentifier)?
            .appendingPathComponent(Self.folderName, isDirectory: true)
    }

    private var rejectedURL: URL {
        inboxURL.appendingPathComponent(Self.rejectedFolderName, isDirectory: true)
    }

    /// Creates the folder so it shows up in the Files app before anything was saved there.
    func ensureFolderExists() {
        try? FileManager.default.createDirectory(at: inboxURL, withIntermediateDirectories: true)
    }

    /// Imports every file in the inbox one by one. Imported files and duplicates are removed from
    /// the inbox; unsupported or unreadable files move to "Nicht importiert" so they are not retried
    /// on every launch.
    func importPendingFiles(into context: ModelContext) async -> Result {
        var result = Result()
        guard !isRunning else { return result }
        isRunning = true
        defer { isRunning = false }

        ensureFolderExists()
        let fileManager = FileManager.default

        // Top-level files of the visible inbox; the "Nicht importiert" folder is skipped.
        var files = regularFiles(in: inboxURL)
        // Each item shared via the extension sits in its own subfolder of the App Group inbox.
        if let sharedInboxURL {
            for folder in directories(in: sharedInboxURL) {
                let contents = regularFiles(in: folder)
                if contents.isEmpty {
                    try? fileManager.removeItem(at: folder)
                }
                files.append(contentsOf: contents)
            }
        }

        for file in files {
            defer { removeSharedItemFolderIfEmpty(containing: file) }

            guard DocumentImportService.supportedExtensions.contains(file.pathExtension.lowercased()) else {
                reject(file, into: &result)
                continue
            }

            do {
                let imported = try await importService.importDocuments(
                    from: [file],
                    into: context,
                    bundleManager: bundleManager
                )
                let report = importService.lastReport

                if !imported.isEmpty {
                    result.importedCount += imported.count
                    try? fileManager.removeItem(at: file)
                } else if !report.skippedDuplicates.isEmpty {
                    result.duplicates.append(contentsOf: report.skippedDuplicates)
                    try? fileManager.removeItem(at: file)
                } else {
                    reject(file, into: &result)
                }
            } catch {
                reject(file, into: &result)
            }
        }

        return result
    }

    private func regularFiles(in folder: URL) -> [URL] {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return contents
            .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func directories(in folder: URL) -> [URL] {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return contents.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
    }

    /// Shared items live in a per-item folder; drop it once its file has been handled.
    private func removeSharedItemFolderIfEmpty(containing file: URL) {
        guard let sharedInboxURL else { return }
        let folder = file.deletingLastPathComponent()
        guard folder.deletingLastPathComponent().standardizedFileURL == sharedInboxURL.standardizedFileURL,
              regularFiles(in: folder).isEmpty else { return }
        try? FileManager.default.removeItem(at: folder)
    }

    /// Moves a file that cannot be imported to "Eingang/Nicht importiert", where the user can see it.
    private func reject(_ file: URL, into result: inout Result) {
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: rejectedURL, withIntermediateDirectories: true)

        var destination = rejectedURL.appendingPathComponent(file.lastPathComponent)
        if fileManager.fileExists(atPath: destination.path) {
            destination = rejectedURL.appendingPathComponent("\(UUID().uuidString.prefix(8))-\(file.lastPathComponent)")
        }
        try? fileManager.moveItem(at: file, to: destination)
        result.rejected.append(file.lastPathComponent)
    }
}
