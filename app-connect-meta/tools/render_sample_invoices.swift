// Renders fictitious German medical invoices used as demo data for App Store screenshots.
// All names, addresses and amounts are made up.
//
// Usage:  swift app-connect-meta/tools/render_sample_invoices.swift <output-dir>

import AppKit
import ImageIO
import UniformTypeIdentifiers

struct Position {
    let code: String
    let text: String
    let amount: String
}

struct Invoice {
    let file: String
    let provider: String
    let specialty: String
    let street: String
    let city: String
    let date: String
    let number: String
    let positions: [Position]
    let total: String
}

let invoices = [
    // Batch 1 → archived bundle (258,75 €)
    Invoice(file: "01-hausarzt.png", provider: "Praxis Dr. med. Anna Berger", specialty: "Fachärztin für Allgemeinmedizin",
            street: "Lindenallee 12", city: "65185 Wiesbaden", date: "02.09.2026", number: "2026-0912",
            positions: [Position(code: "1", text: "Beratung, auch telefonisch", amount: "10,72"),
                        Position(code: "5", text: "Symptombezogene Untersuchung", amount: "10,72"),
                        Position(code: "250", text: "Blutentnahme", amount: "4,20"),
                        Position(code: "3511", text: "Laboruntersuchung", amount: "61,96")],
            total: "87,60"),
    Invoice(file: "02-zahnarzt.png", provider: "Zahnarztpraxis Weber und Kollegen", specialty: "Zahnmedizin",
            street: "Am Markt 3", city: "55116 Mainz", date: "11.09.2026", number: "Z-48211",
            positions: [Position(code: "0010", text: "Eingehende Untersuchung", amount: "22,64"),
                        Position(code: "1040", text: "Professionelle Zahnreinigung", amount: "101,71")],
            total: "124,35"),
    Invoice(file: "03-apotheke.png", provider: "Löwen Apotheke", specialty: "Inh. Apothekerin M. Schmidt",
            street: "Bahnhofstraße 8", city: "65185 Wiesbaden", date: "15.09.2026", number: "A-77310",
            positions: [Position(code: "PZN", text: "Ibuprofen 600 mg, 50 St.", amount: "18,90"),
                        Position(code: "PZN", text: "Pantoprazol 20 mg, 30 St.", amount: "27,90")],
            total: "46,80"),
    // Batch 2 → ready bundle (273,25 €)
    Invoice(file: "04-orthopaedie.png", provider: "Orthopädie am Kurpark", specialty: "Dr. med. Jonas Klein",
            street: "Kurhausplatz 5", city: "65189 Wiesbaden", date: "06.10.2026", number: "OK-2026-551",
            positions: [Position(code: "1", text: "Beratung", amount: "10,72"),
                        Position(code: "7", text: "Untersuchung Bewegungsorgane", amount: "21,45"),
                        Position(code: "5030", text: "Röntgen Lendenwirbelsäule", amount: "80,73")],
            total: "112,90"),
    Invoice(file: "05-labor.png", provider: "Medizinisches Labor Rhein-Main", specialty: "Laboratoriumsmedizin",
            street: "Industriestraße 40", city: "65203 Wiesbaden", date: "09.10.2026", number: "L-990127",
            positions: [Position(code: "3550", text: "Blutbild", amount: "4,08"),
                        Position(code: "3562", text: "Cholesterin", amount: "2,33"),
                        Position(code: "4144", text: "Vitamin D", amount: "57,94")],
            total: "64,35"),
    Invoice(file: "06-physio.png", provider: "Physiotherapie Lehmann", specialty: "Krankengymnastik und Massage",
            street: "Rosenweg 21", city: "65191 Wiesbaden", date: "20.10.2026", number: "P-3318",
            positions: [Position(code: "KG", text: "Krankengymnastik, 4 Behandlungen", amount: "96,00")],
            total: "96,00"),
    // Batch 3 → pending (172,60 €)
    Invoice(file: "07-augenarzt.png", provider: "Augenzentrum Biebrich", specialty: "Dr. med. Sara Yilmaz",
            street: "Rheingaustraße 77", city: "65203 Wiesbaden", date: "04.11.2026", number: "AZ-17420",
            positions: [Position(code: "1240", text: "Spaltlampenmikroskopie", amount: "10,26"),
                        Position(code: "1256", text: "Tonometrie", amount: "13,99"),
                        Position(code: "A1242", text: "Netzhautuntersuchung", amount: "54,15")],
            total: "78,40"),
    Invoice(file: "08-hautarzt.png", provider: "Hautarztpraxis Neumann", specialty: "Dermatologie",
            street: "Taunusstraße 9", city: "65183 Wiesbaden", date: "18.11.2026", number: "HN-6604",
            positions: [Position(code: "1", text: "Beratung", amount: "10,72"),
                        Position(code: "750", text: "Auflichtmikroskopie", amount: "83,48")],
            total: "94,20"),
]

let width = 1240, height = 1754

func draw(_ text: String, at point: CGPoint, size: CGFloat, weight: NSFont.Weight = .regular,
          color: NSColor = .black, alignRight: Bool = false) {
    let attributed = NSAttributedString(string: text, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
    ])
    var origin = point
    if alignRight { origin.x -= attributed.size().width }
    // Flipped context: y grows downward.
    attributed.draw(at: origin)
}

func render(_ invoice: Invoice, to url: URL) throws {
    // noneSkipLast → opaque bitmap without alpha.
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(height))
    ctx.scaleBy(x: 1, y: -1)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)

    NSColor.white.setFill()
    NSRect(x: 0, y: 0, width: width, height: height).fill()

    let gray = NSColor(white: 0.35, alpha: 1)
    let left: CGFloat = 110, right: CGFloat = CGFloat(width) - 110

    draw(invoice.provider, at: CGPoint(x: left, y: 110), size: 44, weight: .bold)
    draw(invoice.specialty, at: CGPoint(x: left, y: 170), size: 28, color: gray)
    draw("\(invoice.street) · \(invoice.city)", at: CGPoint(x: left, y: 210), size: 26, color: gray)

    NSColor(red: 0.12, green: 0.58, blue: 0.44, alpha: 1).setFill()
    NSRect(x: left, y: 270, width: right - left, height: 4).fill()

    draw("Herrn Max Mustermann", at: CGPoint(x: left, y: 330), size: 28)
    draw("Musterstraße 1", at: CGPoint(x: left, y: 370), size: 28)
    draw("65185 Wiesbaden", at: CGPoint(x: left, y: 410), size: 28)

    draw("Rechnungsdatum: \(invoice.date)", at: CGPoint(x: right, y: 330), size: 28, alignRight: true)
    draw("Rechnungsnr.: \(invoice.number)", at: CGPoint(x: right, y: 370), size: 28, alignRight: true)

    draw("Privatrechnung", at: CGPoint(x: left, y: 540), size: 40, weight: .semibold)

    var y: CGFloat = 640
    draw("Ziffer", at: CGPoint(x: left, y: y), size: 26, weight: .semibold, color: gray)
    draw("Leistung", at: CGPoint(x: left + 170, y: y), size: 26, weight: .semibold, color: gray)
    draw("EUR", at: CGPoint(x: right, y: y), size: 26, weight: .semibold, color: gray, alignRight: true)
    y += 50
    NSColor(white: 0.85, alpha: 1).setFill()
    NSRect(x: left, y: y, width: right - left, height: 2).fill()
    y += 25
    for position in invoice.positions {
        draw(position.code, at: CGPoint(x: left, y: y), size: 28)
        draw(position.text, at: CGPoint(x: left + 170, y: y), size: 28)
        draw(position.amount, at: CGPoint(x: right, y: y), size: 28, alignRight: true)
        y += 56
    }
    y += 20
    NSColor(white: 0.85, alpha: 1).setFill()
    NSRect(x: left, y: y, width: right - left, height: 2).fill()
    y += 40
    draw("Rechnungsbetrag: \(invoice.total) €", at: CGPoint(x: right, y: y), size: 36, weight: .bold, alignRight: true)

    draw("Zahlbar innerhalb von 30 Tagen ohne Abzug.", at: CGPoint(x: left, y: 1500), size: 24, color: gray)
    draw("Musterbank · IBAN DE00 0000 0000 0000 0000 00", at: CGPoint(x: left, y: 1540), size: 24, color: gray)

    NSGraphicsContext.restoreGraphicsState()
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
}

let out = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for invoice in invoices {
    try render(invoice, to: out.appendingPathComponent(invoice.file))
    print("wrote", invoice.file)
}
