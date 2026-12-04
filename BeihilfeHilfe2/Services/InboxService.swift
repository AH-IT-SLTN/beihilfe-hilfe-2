import Foundation
import SwiftData

/// The "Eingang" folder inside the app's Documents directory, visible in the Files app under
/// "Auf meinem iPhone → Beihilfe Hilfe 2.0". Anything saved there via "In Dateien sichern" is
/// imported the next time the app becomes active.
@MainActor
final class InboxService {
    static let shared = InboxService()

    nonisolated static let folderName = "Eingang"
    nonisolated static let rejectedFolderName = "Nicht importiert"

    struct Result {
        var importedCount = 0
        var duplicates: [String] = []
        var rejected: [String] = []

        var message: String? {
            var parts: [String] = []
            if importedCount > 0 {
                parts.append("\(importedCount) Beleg(e) aus „\(InboxService.folderName)“ importiert.")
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
        let files = (try? fileManager.contentsOfDirectory(
            at: inboxURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            // Only top-level files; the "Nicht importiert" folder is skipped.
            guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }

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
