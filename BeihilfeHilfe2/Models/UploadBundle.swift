import Foundation
import SwiftData

enum BundleStatus: String, Codable, CaseIterable {
    case ready
    case uploaded
    case archived

    var displayName: String {
        switch self {
        case .ready: "Bereit zum Upload"
        case .uploaded: "Hochgeladen"
        case .archived: "Archiviert"
        }
    }
}

@Model
final class UploadBundle {
    var id: UUID
    var transactionID: String
    var statusRaw: String
    var thresholdCents: Int
    var totalAmountCents: Int
    var createdAt: Date
    var uploadedAt: Date?
    var archivedAt: Date?
    var notes: String?

    @Relationship(deleteRule: .nullify)
    var invoices: [MedicalInvoice]

    var status: BundleStatus {
        get { BundleStatus(rawValue: statusRaw) ?? .ready }
        set { statusRaw = newValue.rawValue }
    }

    var totalAmount: Decimal {
        Decimal(totalAmountCents) / 100
    }

    init(
        transactionID: String,
        thresholdCents: Int,
        invoices: [MedicalInvoice] = [],
        status: BundleStatus = .ready
    ) {
        self.id = UUID()
        self.transactionID = transactionID
        self.statusRaw = status.rawValue
        self.thresholdCents = thresholdCents
        self.invoices = invoices
        self.totalAmountCents = invoices.reduce(0) { $0 + $1.amountCents }
        self.createdAt = Date()
    }

    func recalculateTotal() {
        totalAmountCents = invoices.reduce(0) { $0 + $1.amountCents }
    }
}

extension UploadBundle: Identifiable {}
