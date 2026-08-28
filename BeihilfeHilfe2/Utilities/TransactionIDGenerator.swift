import Foundation

enum TransactionIDGenerator {
    static func generate() -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyyMMdd"
        let datePart = dateFormatter.string(from: Date())
        let randomPart = String(format: "%08X", UInt32.random(in: 0 ... UInt32.max))
        return "BH2-\(datePart)-\(randomPart)"
    }
}
