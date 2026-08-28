import Foundation
import SwiftData

@Model
final class AppSettings {
    var id: UUID
    var thresholdCents: Int
    var watchedFolderBookmarkData: Data?
    var watchedFolderName: String?
    var autoBundleEnabled: Bool
    var updatedAt: Date

    var thresholdAmount: Decimal {
        get { Decimal(thresholdCents) / 100 }
        set { thresholdCents = NSDecimalNumber(decimal: newValue).intValue }
    }

    init(thresholdCents: Int = 25_000) {
        self.id = UUID()
        self.thresholdCents = thresholdCents
        self.autoBundleEnabled = true
        self.updatedAt = Date()
    }
}
