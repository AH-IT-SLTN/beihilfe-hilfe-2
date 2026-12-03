// Renders App Store Connect creative assets (product page header, search results,
// universal asset) for Beihilfe Hilfe 2.0 in the pastel brand style.
//
// Usage:  swift app-connect-meta/tools/render_artwork.swift <output-dir>
// Pass --guides to additionally write preview files with the art safe area outlined.

import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// MARK: - Brand palette (see BeihilfeHilfe2/Marketing/README.md)

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let background = rgb(0xF8F7F4)
let mint = rgb(0xB8E8D8)
let lavender = rgb(0xD4C5F9)
let peach = rgb(0xF9D3C2)
let sky = rgb(0xC5E4F9)
let coral = rgb(0xF4927C)
let green = rgb(0x1F9470)      // AppTheme.primaryAction
let ink = rgb(0x3D3D3D)
let line = rgb(0xDCDDE2)

// MARK: - Asset definitions (Apple: Creative assets specifications)

struct Asset {
    let fileName: String
    let size: CGSize
    /// Art safe area in top-left-origin pixel coordinates, as published by Apple.
    let safeArea: CGRect
}

let assets = [
    Asset(fileName: "header-21x9-3840x1646.png",
          size: CGSize(width: 3840, height: 1646),
          safeArea: CGRect(x: 1097, y: 493, width: 1646, height: 661)),
    Asset(fileName: "search-results-3x2-3840x2560.png",
          size: CGSize(width: 3840, height: 2560),
          safeArea: CGRect(x: 836, y: 765, width: 2168, height: 1030)),
    Asset(fileName: "universal-16x9-5244x2950.png",
          size: CGSize(width: 5244, height: 2950),
          safeArea: CGRect(x: 1921, y: 660, width: 1402, height: 962)),
]

// MARK: - Drawing helpers

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// Soft pastel blob: a radial gradient fading to transparent.
func blob(_ ctx: CGContext, center: CGPoint, radius: CGFloat, color: CGColor) {
    let clear = color.copy(alpha: 0)!
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                              colors: [color, color.copy(alpha: 0.75)!, clear] as CFArray,
                              locations: [0, 0.55, 1])!
    ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                           endCenter: center, endRadius: radius, options: [])
}

func withShadow(_ ctx: CGContext, blur: CGFloat, offsetY: CGFloat, alpha: CGFloat = 0.12, _ body: () -> Void) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -offsetY), blur: blur, color: rgb(0x2A3040, alpha))
    body()
    ctx.restoreGState()
}

func heartPath(center c: CGPoint, width w: CGFloat) -> CGPath {
    let p = CGMutablePath()
    let h = w * 0.9
    let top = c.y + h * 0.42
    let bottom = c.y - h * 0.5
    p.move(to: CGPoint(x: c.x, y: bottom))
    p.addCurve(to: CGPoint(x: c.x - w / 2, y: top - h * 0.08),
               control1: CGPoint(x: c.x - w * 0.22, y: bottom + h * 0.22),
               control2: CGPoint(x: c.x - w / 2, y: c.y))
    p.addArc(center: CGPoint(x: c.x - w / 4, y: top - h * 0.08), radius: w / 4,
             startAngle: .pi, endAngle: 0, clockwise: true)
    p.addArc(center: CGPoint(x: c.x + w / 4, y: top - h * 0.08), radius: w / 4,
             startAngle: .pi, endAngle: 0, clockwise: true)
    p.addCurve(to: CGPoint(x: c.x, y: bottom),
               control1: CGPoint(x: c.x + w / 2, y: c.y),
               control2: CGPoint(x: c.x + w * 0.22, y: bottom + h * 0.22))
    p.closeSubpath()
    return p
}

/// Document with folded corner, heart and upload arrow — the app icon motif.
func drawMainDocument(_ ctx: CGContext, rect r: CGRect) {
    let radius = r.width * 0.12
    let fold = r.width * 0.28
    let body = CGMutablePath()
    body.move(to: CGPoint(x: r.minX + radius, y: r.minY))
    body.addLine(to: CGPoint(x: r.maxX - radius, y: r.minY))
    body.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + radius), control: CGPoint(x: r.maxX, y: r.minY))
    body.addLine(to: CGPoint(x: r.maxX, y: r.maxY - fold))
    body.addLine(to: CGPoint(x: r.maxX - fold, y: r.maxY))
    body.addLine(to: CGPoint(x: r.minX + radius, y: r.maxY))
    body.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - radius), control: CGPoint(x: r.minX, y: r.maxY))
    body.addLine(to: CGPoint(x: r.minX, y: r.minY + radius))
    body.addQuadCurve(to: CGPoint(x: r.minX + radius, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
    body.closeSubpath()

    withShadow(ctx, blur: r.width * 0.18, offsetY: r.width * 0.06, alpha: 0.16) {
        ctx.addPath(body)
        ctx.setFillColor(rgb(0xFFFFFF))
        ctx.fillPath()
    }

    // Folded corner
    let corner = CGMutablePath()
    corner.move(to: CGPoint(x: r.maxX, y: r.maxY - fold))
    corner.addLine(to: CGPoint(x: r.maxX - fold * 0.82, y: r.maxY - fold))
    corner.addQuadCurve(to: CGPoint(x: r.maxX - fold, y: r.maxY - fold * 0.82),
                        control: CGPoint(x: r.maxX - fold, y: r.maxY - fold))
    corner.addLine(to: CGPoint(x: r.maxX - fold, y: r.maxY))
    corner.closeSubpath()
    ctx.addPath(corner)
    ctx.setFillColor(rgb(0xE4EAF6))
    ctx.fillPath()

    // Heart
    let heartCenter = CGPoint(x: r.midX, y: r.minY + r.height * 0.56)
    ctx.addPath(heartPath(center: heartCenter, width: r.width * 0.42))
    ctx.setFillColor(coral)
    ctx.fillPath()

    // Upload arrow
    let arrowTop = CGPoint(x: r.midX, y: r.minY + r.height * 0.33)
    let arrowBottom = CGPoint(x: r.midX, y: r.minY + r.height * 0.13)
    let head = r.width * 0.1
    ctx.setStrokeColor(coral)
    ctx.setLineWidth(r.width * 0.045)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: arrowBottom)
    ctx.addLine(to: arrowTop)
    ctx.move(to: CGPoint(x: arrowTop.x - head, y: arrowTop.y - head))
    ctx.addLine(to: arrowTop)
    ctx.addLine(to: CGPoint(x: arrowTop.x + head, y: arrowTop.y - head))
    ctx.strokePath()
}

/// Small tilted receipt card with placeholder text lines.
func drawReceipt(_ ctx: CGContext, rect r: CGRect, angle: CGFloat, tint: CGColor) {
    ctx.saveGState()
    ctx.translateBy(x: r.midX, y: r.midY)
    ctx.rotate(by: angle)
    let local = CGRect(x: -r.width / 2, y: -r.height / 2, width: r.width, height: r.height)
    withShadow(ctx, blur: r.width * 0.14, offsetY: r.width * 0.04, alpha: 0.10) {
        ctx.addPath(roundedRect(local, r.width * 0.09))
        ctx.setFillColor(rgb(0xFFFFFF))
        ctx.fillPath()
    }
    // Tinted header band
    ctx.saveGState()
    ctx.addPath(roundedRect(local, r.width * 0.09))
    ctx.clip()
    ctx.setFillColor(tint)
    ctx.fill(CGRect(x: local.minX, y: local.maxY - local.height * 0.2, width: local.width, height: local.height * 0.2))
    ctx.restoreGState()

    ctx.setLineCap(.round)
    ctx.setLineWidth(r.width * 0.045)
    ctx.setStrokeColor(line)
    let inset = local.width * 0.16
    let widths: [CGFloat] = [0.68, 0.5, 0.62, 0.42]
    for (i, w) in widths.enumerated() {
        let y = local.maxY - local.height * (0.34 + CGFloat(i) * 0.12)
        ctx.move(to: CGPoint(x: local.minX + inset, y: y))
        ctx.addLine(to: CGPoint(x: local.minX + inset + (local.width - 2 * inset) * w, y: y))
    }
    ctx.strokePath()
    // Amount line in brand green
    ctx.setStrokeColor(green)
    let amountY = local.minY + local.height * 0.14
    ctx.move(to: CGPoint(x: local.maxX - inset - local.width * 0.3, y: amountY))
    ctx.addLine(to: CGPoint(x: local.maxX - inset, y: amountY))
    ctx.strokePath()
    ctx.restoreGState()
}

/// Circular progress badge — "collected towards the 250 € threshold".
func drawProgressBadge(_ ctx: CGContext, center c: CGPoint, radius rad: CGFloat) {
    withShadow(ctx, blur: rad * 0.5, offsetY: rad * 0.12) {
        ctx.addEllipse(in: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2))
        ctx.setFillColor(rgb(0xFFFFFF))
        ctx.fillPath()
    }
    let ringRadius = rad * 0.7
    ctx.setLineWidth(rad * 0.16)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(mint)
    ctx.addArc(center: c, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    ctx.setStrokeColor(green)
    ctx.addArc(center: c, radius: ringRadius, startAngle: .pi / 2, endAngle: .pi / 2 - .pi * 2 * 0.78, clockwise: true)
    ctx.strokePath()

    // Euro sign
    let font = NSFont.systemFont(ofSize: rad * 0.72, weight: .semibold)
    let text = NSAttributedString(string: "€", attributes: [
        .font: font,
        .foregroundColor: NSColor(cgColor: ink)!,
    ])
    let ns = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ns
    let size = text.size()
    text.draw(at: CGPoint(x: c.x - size.width / 2, y: c.y - size.height / 2 + font.descender * 0.25))
    NSGraphicsContext.restoreGraphicsState()
}

/// Shield with lock — "data stays on device".
func drawShieldBadge(_ ctx: CGContext, center c: CGPoint, radius rad: CGFloat) {
    withShadow(ctx, blur: rad * 0.5, offsetY: rad * 0.12) {
        ctx.addEllipse(in: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2))
        ctx.setFillColor(rgb(0xFFFFFF))
        ctx.fillPath()
    }
    let w = rad * 0.95
    let h = rad * 1.1
    let top = c.y + h * 0.5
    let shield = CGMutablePath()
    shield.move(to: CGPoint(x: c.x, y: top))
    shield.addCurve(to: CGPoint(x: c.x + w / 2, y: top - h * 0.16),
                    control1: CGPoint(x: c.x + w * 0.2, y: top - h * 0.1),
                    control2: CGPoint(x: c.x + w * 0.4, y: top - h * 0.12))
    shield.addCurve(to: CGPoint(x: c.x, y: top - h),
                    control1: CGPoint(x: c.x + w / 2, y: top - h * 0.6),
                    control2: CGPoint(x: c.x + w * 0.25, y: top - h * 0.85))
    shield.addCurve(to: CGPoint(x: c.x - w / 2, y: top - h * 0.16),
                    control1: CGPoint(x: c.x - w * 0.25, y: top - h * 0.85),
                    control2: CGPoint(x: c.x - w / 2, y: top - h * 0.6))
    shield.addCurve(to: CGPoint(x: c.x, y: top),
                    control1: CGPoint(x: c.x - w * 0.4, y: top - h * 0.12),
                    control2: CGPoint(x: c.x - w * 0.2, y: top - h * 0.1))
    shield.closeSubpath()
    ctx.addPath(shield)
    ctx.setFillColor(rgb(0xD9F2E9))
    ctx.fillPath()

    // Checkmark
    ctx.setStrokeColor(green)
    ctx.setLineWidth(rad * 0.12)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: c.x - w * 0.2, y: c.y - h * 0.02))
    ctx.addLine(to: CGPoint(x: c.x - w * 0.04, y: c.y - h * 0.17))
    ctx.addLine(to: CGPoint(x: c.x + w * 0.22, y: c.y + h * 0.12))
    ctx.strokePath()
}

// MARK: - Scene

func drawScene(_ ctx: CGContext, asset: Asset) {
    let W = asset.size.width
    let H = asset.size.height
    // Convert Apple's top-left-origin safe area into CoreGraphics (bottom-left) space.
    let s = CGRect(x: asset.safeArea.minX, y: H - asset.safeArea.maxY,
                   width: asset.safeArea.width, height: asset.safeArea.height)

    // Background + atmospheric blobs spread across the full canvas (auxiliary area).
    ctx.setFillColor(background)
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    let m = max(W, H)
    blob(ctx, center: CGPoint(x: W * 0.08, y: H * 0.85), radius: m * 0.38, color: mint)
    blob(ctx, center: CGPoint(x: W * 0.92, y: H * 0.95), radius: m * 0.34, color: lavender)
    blob(ctx, center: CGPoint(x: W * 0.05, y: H * 0.05), radius: m * 0.30, color: peach)
    blob(ctx, center: CGPoint(x: W * 0.95, y: H * 0.08), radius: m * 0.36, color: sky)
    blob(ctx, center: CGPoint(x: s.midX, y: s.midY), radius: s.height * 0.9, color: rgb(0xFFFFFF, 0.9))

    // Subject, sized to the safe area so nothing important is cropped on any device.
    let unit = min(s.height, s.width / 2.2)
    let docH = unit * 0.9
    let docW = docH * 0.76
    let doc = CGRect(x: s.midX - docW / 2, y: s.midY - docH / 2, width: docW, height: docH)

    drawReceipt(ctx, rect: CGRect(x: doc.minX - docW * 0.78, y: s.midY - docH * 0.36, width: docW * 0.62, height: docH * 0.7),
                angle: 0.16, tint: mint)
    drawReceipt(ctx, rect: CGRect(x: doc.minX - docW * 0.4, y: s.midY - docH * 0.28, width: docW * 0.62, height: docH * 0.7),
                angle: 0.07, tint: lavender)
    drawMainDocument(ctx, rect: doc)
    drawProgressBadge(ctx, center: CGPoint(x: doc.maxX + docW * 0.55, y: s.midY + docH * 0.18), radius: unit * 0.17)
    drawShieldBadge(ctx, center: CGPoint(x: doc.maxX + docW * 0.42, y: s.midY - docH * 0.26), radius: unit * 0.13)
}

func drawGuides(_ ctx: CGContext, asset: Asset) {
    let H = asset.size.height
    let s = CGRect(x: asset.safeArea.minX, y: H - asset.safeArea.maxY,
                   width: asset.safeArea.width, height: asset.safeArea.height)
    ctx.setStrokeColor(rgb(0xFF0000))
    ctx.setLineWidth(6)
    ctx.setLineDash(phase: 0, lengths: [30, 20])
    ctx.stroke(s)
}

// MARK: - Output

func render(_ asset: Asset, to url: URL, guides: Bool) throws {
    let width = Int(asset.size.width)
    let height = Int(asset.size.height)
    // noneSkipLast → no alpha channel in the written PNG (App Store requirement).
    guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
        throw NSError(domain: "render", code: 1)
    }
    ctx.interpolationQuality = .high
    ctx.setShouldAntialias(true)
    drawScene(ctx, asset: asset)
    if guides { drawGuides(ctx, asset: asset) }

    guard let image = ctx.makeImage(),
          let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "render", code: 2)
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { throw NSError(domain: "render", code: 3) }
    print("wrote \(url.path) (\(width)×\(height))")
}

let args = CommandLine.arguments.dropFirst()
let withGuides = args.contains("--guides")
guard let outDir = args.first(where: { !$0.hasPrefix("--") }) else {
    print("usage: swift render_artwork.swift <output-dir> [--guides]")
    exit(1)
}
let outURL = URL(fileURLWithPath: outDir, isDirectory: true)
try FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)
for asset in assets {
    try render(asset, to: outURL.appendingPathComponent(asset.fileName), guides: false)
    if withGuides {
        let previewDir = outURL.appendingPathComponent("_safe-area-previews", isDirectory: true)
        try FileManager.default.createDirectory(at: previewDir, withIntermediateDirectories: true)
        try render(asset, to: previewDir.appendingPathComponent(asset.fileName), guides: true)
    }
}
