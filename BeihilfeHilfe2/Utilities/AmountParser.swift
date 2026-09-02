import Foundation

enum AmountParser {
    static func parseEuro(_ text: String) -> Decimal? {
        var value = text
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespaces)

        guard !value.isEmpty else { return nil }

        if value.contains(",") {
            // German format: 1.234,56 or 87,60
            value = value.replacingOccurrences(of: ".", with: "")
            value = value.replacingOccurrences(of: ",", with: ".")
        } else if value.contains(".") {
            // Allow 87.60 as decimal separator
            let parts = value.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count <= 2 else { return nil }
        }

        guard let decimal = Decimal(string: value), decimal >= 0 else {
            return nil
        }

        return decimal
    }

    static func cents(from text: String) -> Int? {
        guard let decimal = parseEuro(text) else { return nil }
        let scaled = NSDecimalNumber(decimal: decimal).multiplying(by: 100)
        return scaled.rounding(accordingToBehavior: nil).intValue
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
