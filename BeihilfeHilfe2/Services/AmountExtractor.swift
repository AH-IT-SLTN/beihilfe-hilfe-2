import Foundation

enum AmountExtractor {
    private static let totalKeywords = [
        "rechnungsbetrag",
        "gesamtbetrag",
        "summe",
        "zu zahlen",
        "endbetrag",
        "betrag",
        "total"
    ]

    private static let amountPattern = #"(?<!\d)(?:€\s*)?(\d{1,3}(?:[.,]\d{3})*[.,]\d{2}|\d+[.,]\d{2})(?:\s*€|\s*EUR)?(?!\d)"#

    static func extractAmount(from text: String) -> Decimal? {
        let normalized = text
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{202F}", with: " ")

        if let keywordAmount = extractFromKeywords(in: normalized) {
            return keywordAmount
        }

        return extractLargestAmount(in: normalized)
    }

    static func extractProvider(from text: String) -> String? {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return lines.first { line in
            line.count >= 3 &&
                !line.contains(where: \.isNumber) &&
                !line.lowercased().contains("rechnung")
        }
    }

    static func extractDate(from text: String) -> Date? {
        let patterns = [
            #"\b(\d{2})\.(\d{2})\.(\d{4})\b"#,
            #"\b(\d{4})-(\d{2})-(\d{2})\b"#
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(text.startIndex..., in: text)
            guard let match = regex.firstMatch(in: text, range: range) else { continue }

            if pattern.contains(".") {
                guard
                    let dayRange = Range(match.range(at: 1), in: text),
                    let monthRange = Range(match.range(at: 2), in: text),
                    let yearRange = Range(match.range(at: 3), in: text),
                    let day = Int(text[dayRange]),
                    let month = Int(text[monthRange]),
                    let year = Int(text[yearRange])
                else { continue }

                var components = DateComponents()
                components.day = day
                components.month = month
                components.year = year
                if let date = Calendar.current.date(from: components) {
                    return date
                }
            } else {
                guard
                    let yearRange = Range(match.range(at: 1), in: text),
                    let monthRange = Range(match.range(at: 2), in: text),
                    let dayRange = Range(match.range(at: 3), in: text),
                    let year = Int(text[yearRange]),
                    let month = Int(text[monthRange]),
                    let day = Int(text[dayRange])
                else { continue }

                var components = DateComponents()
                components.day = day
                components.month = month
                components.year = year
                if let date = Calendar.current.date(from: components) {
                    return date
                }
            }
        }

        return nil
    }

    private static func extractFromKeywords(in text: String) -> Decimal? {
        let lowercased = text.lowercased()
        let lines = lowercased.components(separatedBy: .newlines)

        for line in lines {
            guard totalKeywords.contains(where: { line.contains($0) }) else { continue }
            if let amount = firstAmount(in: line) {
                return amount
            }
        }

        return nil
    }

    private static func extractLargestAmount(in text: String) -> Decimal? {
        guard let regex = try? NSRegularExpression(pattern: amountPattern, options: [.caseInsensitive]) else {
            return nil
        }

        let range = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, range: range)

        return matches.compactMap { match -> Decimal? in
            guard let amountRange = Range(match.range(at: 1), in: text) else { return nil }
            return parseAmount(String(text[amountRange]))
        }.max()
    }

    private static func firstAmount(in line: String) -> Decimal? {
        guard let regex = try? NSRegularExpression(pattern: amountPattern, options: [.caseInsensitive]) else {
            return nil
        }

        let range = NSRange(line.startIndex..., in: line)
        guard
            let match = regex.firstMatch(in: line, range: range),
            let amountRange = Range(match.range(at: 1), in: line)
        else { return nil }

        return parseAmount(String(line[amountRange]))
    }

    private static func parseAmount(_ raw: String) -> Decimal? {
        var value = raw.trimmingCharacters(in: .whitespaces)

        if value.contains(","), value.contains(".") {
            value = value.replacingOccurrences(of: ".", with: "")
            value = value.replacingOccurrences(of: ",", with: ".")
        } else if value.contains(",") {
            value = value.replacingOccurrences(of: ",", with: ".")
        }

        return Decimal(string: value)
    }
}
