import Foundation

/// The application form data sent encrypted with the finished application.
///
/// The portal sends the legacy short-application fields wrapped in a single form result named
/// `::LEGACY::`. Text values are strings and checkbox values booleans, in the portal's field order.
struct EBeihilfeMetadata: Sendable {
    var antragsArt: AntragsArt
    var stammdaten: EBeihilfeClient.Stammdaten
    var receivesPension: Bool
    var rentenMitteilung: RentenMitteilung
    var pensionRecipientSince: Date?
    var objectsToTelework: Bool
    /// Total amount in whole euros (the form only accepts whole euros).
    var totalEuros: Int
    var documentCount: Int
    var receivedDate = Date()

    /// Rounds cents to whole euros, half up (e.g. 312,50 € → 313 €).
    static func roundedEuros(fromCents cents: Int) -> Int {
        (cents + 50) / 100
    }

    func jsonString() throws -> String {
        let isKurzantrag = antragsArt == .kurzantrag
        let pension = isKurzantrag && receivesPension

        let results: [Result] = [
            .text("Nachname", stammdaten.nachname),
            .text("Vorname", stammdaten.vorname),
            .text("Geburtsdatum", stammdaten.gebdat),
            .text("Personalnummer", stammdaten.personalnummer),
            .text("EMailAdresse", stammdaten.email),
            .text("antragsArt", String(antragsArt.rawValue)),
            .checkbox("WiderspruchTelearbeit", isKurzantrag && objectsToTelework),
            .checkbox("Rente", pension),
            .checkbox("LiegtVor", pension && rentenMitteilung == .liegtVor),
            .checkbox("IstBeigefuegt", pension && rentenMitteilung == .istBeigefuegt),
            .text("VersorgungsempfaengerSeit", isKurzantrag ? pensionRecipientSince.map(Self.germanDate) ?? "" : ""),
            .text("Gesamtbetrag", isKurzantrag ? String(totalEuros) : ""),
            .text("AnzahlBelege", isKurzantrag ? String(documentCount) : ""),
            .text("Eingangsdatum", Self.germanDate(receivedDate))
        ]

        let payload = Payload(formResults: [
            FormResult(
                templateName: "::LEGACY::",
                formId: UUID().uuidString.lowercased(),
                isValid: true,
                createdAt: Self.isoTimestamp(Date()),
                isMandatory: true,
                results: results
            )
        ])

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        return String(decoding: try encoder.encode(payload), as: UTF8.self)
    }

    /// German date like the portal's `toLocaleDateString("de-DE")`: 04.12.2026.
    private static func germanDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.timeZone = .current
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter.string(from: date)
    }

    /// JavaScript `Date.toJSON()` format: UTC with milliseconds.
    private static func isoTimestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: date)
    }

    private struct Payload: Encodable {
        let formResults: [FormResult]
    }

    private struct FormResult: Encodable {
        let templateName: String
        let formId: String
        let isValid: Bool
        let createdAt: String
        let isMandatory: Bool
        let results: [Result]
    }

    private enum Result: Encodable {
        case text(String, String)
        case checkbox(String, Bool)

        private enum CodingKeys: String, CodingKey {
            case type = "$type"
            case name
            case value
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case .text(let name, let value):
                try container.encode("text", forKey: .type)
                try container.encode(name, forKey: .name)
                try container.encode(value, forKey: .value)
            case .checkbox(let name, let value):
                try container.encode("checkbox", forKey: .type)
                try container.encode(name, forKey: .name)
                try container.encode(value, forKey: .value)
            }
        }
    }
}
