import Foundation
import SwiftData

@MainActor
final class UploadBundleManager {
    func settings(in context: ModelContext) throws -> AppSettings {
        let descriptor = FetchDescriptor<AppSettings>()
        if let existing = try context.fetch(descriptor).first {
            return existing
        }

        let settings = AppSettings()
        context.insert(settings)
        try context.save()
        return settings
    }

    func pendingTotalCents(in context: ModelContext) throws -> Int {
        let descriptor = FetchDescriptor<MedicalInvoice>(
            predicate: #Predicate { $0.statusRaw == "pending" }
        )
        return try context.fetch(descriptor).reduce(0) { $0 + $1.amountCents }
    }

    func createBundlesIfNeeded(in context: ModelContext) throws {
        let settings = try settings(in: context)
        guard settings.autoBundleEnabled else { return }

        while try pendingTotalCents(in: context) >= settings.thresholdCents {
            try createNextBundle(in: context, thresholdCents: settings.thresholdCents)
        }
    }

    @discardableResult
    func createNextBundle(in context: ModelContext, thresholdCents: Int? = nil) throws -> UploadBundle? {
        let settings = try settings(in: context)
        let threshold = thresholdCents ?? settings.thresholdCents

        let descriptor = FetchDescriptor<MedicalInvoice>(
            predicate: #Predicate { $0.statusRaw == "pending" },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        let pendingInvoices = try context.fetch(descriptor)
        guard !pendingInvoices.isEmpty else { return nil }

        var selected: [MedicalInvoice] = []
        var runningTotal = 0

        for invoice in pendingInvoices {
            selected.append(invoice)
            runningTotal += invoice.amountCents
            if runningTotal >= threshold {
                break
            }
        }

        guard runningTotal >= threshold else { return nil }

        let bundle = UploadBundle(
            transactionID: TransactionIDGenerator.generate(),
            thresholdCents: threshold,
            invoices: selected
        )

        for invoice in selected {
            invoice.status = .bundled
            invoice.updatedAt = Date()
        }

        context.insert(bundle)
        try context.save()
        return bundle
    }

    func markBundleAsUploaded(_ bundle: UploadBundle, in context: ModelContext) throws {
        bundle.status = .uploaded
        bundle.uploadedAt = Date()

        for invoice in bundle.invoices {
            invoice.status = .uploaded
            invoice.updatedAt = Date()
        }

        try context.save()
        try ArchiveService.shared.archive(bundle: bundle, in: context)
    }

    func unarchiveBundle(_ bundle: UploadBundle, in context: ModelContext) throws {
        try ArchiveService.shared.unarchive(bundle: bundle, in: context)
    }

    /// Deletes an invoice and its stored file. A ready bundle that falls below its threshold is
    /// dissolved so its remaining invoices become pending again; empty bundles are removed.
    func deleteInvoice(_ invoice: MedicalInvoice, in context: ModelContext) throws {
        let bundle = invoice.uploadBundle

        if let bundle {
            bundle.invoices.removeAll { $0.id == invoice.id }
            bundle.recalculateTotal()
        }

        DocumentImportService().deleteStoredFile(for: invoice)
        context.delete(invoice)

        if let bundle {
            if bundle.invoices.isEmpty {
                context.delete(bundle)
            } else if bundle.status == .ready, bundle.totalAmountCents < bundle.thresholdCents {
                for remaining in bundle.invoices {
                    remaining.status = .pending
                    remaining.updatedAt = Date()
                }
                bundle.invoices.removeAll()
                context.delete(bundle)
            }
        }

        try context.save()
        try createBundlesIfNeeded(in: context)
    }

    func updateInvoiceAmount(
        _ invoice: MedicalInvoice,
        amountCents: Int,
        in context: ModelContext
    ) throws {
        invoice.setAmountCents(amountCents)

        if let bundle = invoice.uploadBundle {
            bundle.recalculateTotal()
        }

        try context.save()

        if invoice.status == .pending {
            try createBundlesIfNeeded(in: context)
        }
    }
}
