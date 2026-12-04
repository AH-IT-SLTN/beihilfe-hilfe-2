import Foundation
import SwiftData

/// Application type sent to eBeihilfe. Raw values are the server's `AntragsType` numbers;
/// while the server runs the legacy submission flow, a Langantrag must be sent as `LANGANTRAG_LEGACY` (3).
enum AntragsArt: Int, CaseIterable, Identifiable {
    case kurzantrag = 1
    case langantrag = 3

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .kurzantrag: "Kurzantrag"
        case .langantrag: "Langantrag"
        }
    }

    var explanation: String {
        switch self {
        case .kurzantrag:
            "Es haben sich gegenüber dem letzten Beihilfeantrag keine Änderungen ergeben."
        case .langantrag:
            "Es haben sich Änderungen ergeben. Den ausgefüllten Langantrag als ersten Beleg beifügen."
        }
    }
}

/// How the pension notice is provided when the applicant or a dependant receives a pension.
enum RentenMitteilung: String, CaseIterable, Identifiable {
    case liegtVor = "liegtvor"
    case istBeigefuegt = "istBeigefuegt"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .liegtVor: "Rentenmitteilung liegt bereits vor"
        case .istBeigefuegt: "Rentenmitteilung ist beigefügt"
        }
    }
}

@Model
final class AppSettings {
    var id: UUID
    var thresholdCents: Int
    var watchedFolderBookmarkData: Data?
    var watchedFolderName: String?
    var autoBundleEnabled: Bool
    /// Beta: submit bundles directly to the eBeihilfe server. Only offered in TestFlight/Xcode builds.
    var serverSubmissionEnabled: Bool = false
    var updatedAt: Date

    // eBeihilfe application defaults. Credentials live in the keychain (`CredentialStore`), not here.
    var antragsArtRaw: Int = AntragsArt.kurzantrag.rawValue
    var receivesPension: Bool = false
    var rentenMitteilungRaw: String = RentenMitteilung.liegtVor.rawValue
    /// "Versorgungsempfänger/in seit" — only for pensioners (Versorgungsempfänger).
    var pensionRecipientSince: Date?
    var objectsToTelework: Bool = false

    var thresholdAmount: Decimal {
        get { Decimal(thresholdCents) / 100 }
        set { thresholdCents = NSDecimalNumber(decimal: newValue).intValue }
    }

    var antragsArt: AntragsArt {
        get { AntragsArt(rawValue: antragsArtRaw) ?? .kurzantrag }
        set { antragsArtRaw = newValue.rawValue }
    }

    var rentenMitteilung: RentenMitteilung {
        get { RentenMitteilung(rawValue: rentenMitteilungRaw) ?? .liegtVor }
        set { rentenMitteilungRaw = newValue.rawValue }
    }

    init(thresholdCents: Int = 25_000) {
        self.id = UUID()
        self.thresholdCents = thresholdCents
        self.autoBundleEnabled = true
        self.updatedAt = Date()
    }
}
