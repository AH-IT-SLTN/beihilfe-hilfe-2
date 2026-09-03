import Foundation
import SwiftData

@MainActor
final class ArchiveService {
    static let shared = ArchiveService()

    func archive(bundle: UploadBundle, in context: ModelContext) throws {
        bundle.status = .archived
        bundle.archivedAt = Date()

        for invoice in bundle.invoices {
            invoice.status = .archived
            invoice.updatedAt = Date()
        }

        try context.save()
    }

    func unarchive(bundle: UploadBundle, in context: ModelContext) throws {
        bundle.status = .uploaded
        bundle.archivedAt = nil

        for invoice in bundle.invoices {
            invoice.status = .uploaded
            invoice.updatedAt = Date()
        }

        try context.save()
    }

    func archivedBundles(in context: ModelContext) throws -> [UploadBundle] {
        let descriptor = FetchDescriptor<UploadBundle>(
            predicate: #Predicate { $0.statusRaw == "archived" },
            sortBy: [SortDescriptor(\.archivedAt, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }
}
