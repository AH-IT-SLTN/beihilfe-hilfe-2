import Foundation
import ImageIO
import PDFKit
import UIKit

/// One page as eBeihilfe expects it: a JPEG plus a PNG thumbnail data URL of at most 72×72 px.
struct SubmissionPage: Sendable {
    let jpegData: Data
    let thumbnailDataURL: String
}

enum SubmissionPageRendererError: LocalizedError {
    case unreadableFile(String)

    var errorDescription: String? {
        switch self {
        case .unreadableFile(let name):
            "„\(name)“ konnte nicht in Bilder umgewandelt werden."
        }
    }
}

/// Converts invoice files into JPEG pages. The eBeihilfe server currently accepts only images,
/// so PDFs are rendered page by page, just like the web portal does in the browser.
enum SubmissionPageRenderer {
    /// PDF pages are rendered at this resolution; A4 becomes about 1654×2339 px.
    static let pdfRenderDPI: CGFloat = 200
    /// Longest edge of any page, matching the portal's cap of A4 at 300 dpi.
    static let maxLongEdge: CGFloat = 3508
    static let maxShortEdge: CGFloat = 2480
    static let jpegQuality: CGFloat = 0.85
    static let thumbnailEdge: CGFloat = 72

    static func pages(for fileURL: URL) throws -> [SubmissionPage] {
        let images: [UIImage]
        if fileURL.pathExtension.lowercased() == "pdf" {
            images = try renderPDF(at: fileURL)
        } else {
            images = try loadImages(at: fileURL)
        }

        return try images.map { image in
            let page = scaledToLimits(image)
            guard let jpeg = page.jpegData(compressionQuality: jpegQuality),
                  let thumbnail = thumbnailDataURL(for: page) else {
                throw SubmissionPageRendererError.unreadableFile(fileURL.lastPathComponent)
            }
            return SubmissionPage(jpegData: jpeg, thumbnailDataURL: thumbnail)
        }
    }

    private static func renderPDF(at url: URL) throws -> [UIImage] {
        guard let document = PDFDocument(url: url), document.pageCount > 0 else {
            throw SubmissionPageRendererError.unreadableFile(url.lastPathComponent)
        }

        let scale = pdfRenderDPI / 72
        return (0..<document.pageCount).compactMap { index in
            guard let page = document.page(at: index) else { return nil }
            let bounds = page.bounds(for: .mediaBox)
            // Respect the page's rotation so landscape pages are not rendered sideways.
            let isRotated = page.rotation % 180 != 0
            let size = CGSize(
                width: (isRotated ? bounds.height : bounds.width) * scale,
                height: (isRotated ? bounds.width : bounds.height) * scale
            )
            return page.thumbnail(of: size, for: .mediaBox)
        }
    }

    /// Loads every frame, so multi-page TIFFs become several pages.
    private static func loadImages(at url: URL) throws -> [UIImage] {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw SubmissionPageRendererError.unreadableFile(url.lastPathComponent)
        }

        let images = (0..<CGImageSourceGetCount(source)).compactMap { index -> UIImage? in
            guard let cgImage = CGImageSourceCreateImageAtIndex(source, index, nil) else { return nil }
            let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
            let exifOrientation = (properties?[kCGImagePropertyOrientation] as? UInt32) ?? 1
            return UIImage(cgImage: cgImage, scale: 1, orientation: UIImage.Orientation(exifOrientation: exifOrientation))
        }

        guard !images.isEmpty else {
            throw SubmissionPageRendererError.unreadableFile(url.lastPathComponent)
        }
        return images
    }

    /// Downscales to the portal's limits and bakes the orientation into the pixels.
    private static func scaledToLimits(_ image: UIImage) -> UIImage {
        let size = image.size
        let longEdge = max(size.width, size.height)
        let shortEdge = min(size.width, size.height)
        let ratio = min(1, maxLongEdge / longEdge, maxShortEdge / shortEdge)
        let target = CGSize(width: (size.width * ratio).rounded(), height: (size.height * ratio).rounded())
        return render(image, size: target, opaque: true)
    }

    private static func thumbnailDataURL(for image: UIImage) -> String? {
        let ratio = min(1, thumbnailEdge / image.size.width, thumbnailEdge / image.size.height)
        let target = CGSize(
            width: max(1, (image.size.width * ratio).rounded()),
            height: max(1, (image.size.height * ratio).rounded())
        )
        guard let png = render(image, size: target, opaque: false).pngData() else { return nil }
        return "data:image/png;base64," + png.base64EncodedString()
    }

    private static func render(_ image: UIImage, size: CGSize, opaque: Bool) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = opaque
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            if opaque {
                UIColor.white.setFill()
                context.fill(CGRect(origin: .zero, size: size))
            }
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

private extension UIImage.Orientation {
    init(exifOrientation: UInt32) {
        switch exifOrientation {
        case 2: self = .upMirrored
        case 3: self = .down
        case 4: self = .downMirrored
        case 5: self = .leftMirrored
        case 6: self = .right
        case 7: self = .rightMirrored
        case 8: self = .left
        default: self = .up
        }
    }
}
