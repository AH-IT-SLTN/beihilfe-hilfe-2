import Foundation
import SwiftData

enum InvoiceStatus: String, Codable, CaseIterable {
    case pending
    case bundled
    case uploaded
    case archived

    var displayName: String {
        switch self {
        case .pending: "Ausstehend"
        case .bundled: "Im Paket"
        case .uploaded: "Hochgeladen"
        case .archived: "Archiviert"
        }
    }
}

@Model
final class MedicalInvoice {
    var id: UUID
    var fileName: String
    var fileBookmarkData: Data?
    var relativePath: String?
    var amountCents: Int
    var ocrText: String?
    /// SHA-256 of the stored file, used to detect re-imports of the same document.
    var contentHash: String?
    var providerName: String?
    var invoiceDate: Date?
    var statusRaw: String
    var createdAt: Date
    var updatedAt: Date

    @Relationship(inverse: \UploadBundle.invoices)
    var uploadBundle: UploadBundle?

    var status: InvoiceStatus {
        get { InvoiceStatus(rawValue: statusRaw) ?? .pending }
        set { statusRaw = newValue.rawValue }
    }

    var amount: Decimal {
        get { Decimal(amountCents) / 100 }
        set {
            amountCents = NSDecimalNumber(decimal: newValue).multiplying(by: 100).intValue
            updatedAt = Date()
        }
    }

    func setAmountCents(_ cents: Int) {
        amountCents = max(0, cents)
        updatedAt = Date()
    }

    init(
        fileName: String,
        fileBookmarkData: Data? = nil,
        relativePath: String? = nil,
        amountCents: Int = 0,
        ocrText: String? = nil,
        contentHash: String? = nil,
        providerName: String? = nil,
        invoiceDate: Date? = nil,
        status: InvoiceStatus = .pending
    ) {
        self.id = UUID()
        self.fileName = fileName
        self.fileBookmarkData = fileBookmarkData
        self.relativePath = relativePath
        self.amountCents = amountCents
        self.ocrText = ocrText
        self.contentHash = contentHash
        self.providerName = providerName
        self.invoiceDate = invoiceDate
        self.statusRaw = status.rawValue
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}

extension MedicalInvoice: Identifiable {}
