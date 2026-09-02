import Foundation

enum AmountParser {
    static func parseEuro(_ text: String) -> Decimal? {
        let normalized = text
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespaces)

        guard let decimal = Decimal(string: normalized), decimal >= 0 else {
            return nil
        }

        return decimal
    }

    static func cents(from text: String) -> Int? {
        guard let decimal = parseEuro(text) else { return nil }
        return NSDecimalNumber(decimal: decimal).multiplying(by: 100).intValue
    }

    static func editableString(fromCents cents: Int) -> String {
        let amount = Decimal(cents) / 100
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: amount as NSDecimalNumber) ?? "0,00"
    }
}
