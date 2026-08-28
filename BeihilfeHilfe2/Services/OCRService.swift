import Foundation
import Vision
import PDFKit
import UIKit

enum OCRError: LocalizedError {
    case unreadableDocument
    case noTextFound

    var errorDescription: String? {
        switch self {
        case .unreadableDocument:
            "Das Dokument konnte nicht gelesen werden."
        case .noTextFound:
            "Es wurde kein Text im Dokument erkannt."
        }
    }
}

actor OCRService {
    static let shared = OCRService()

    func recognizeText(from url: URL) async throws -> String {
        let fileExtension = url.pathExtension.lowercased()

        if fileExtension == "pdf" {
            return try await recognizeTextFromPDF(url: url)
        }

        guard let image = UIImage(contentsOfFile: url.path) else {
            throw OCRError.unreadableDocument
        }

        return try await recognizeText(from: image)
    }

    func recognizeText(from image: UIImage) async throws -> String {
        guard let cgImage = image.cgImage else {
            throw OCRError.unreadableDocument
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                let text = observations
                    .compactMap { $0.topCandidates(1).first?.string }
                    .joined(separator: "\n")

                if text.isEmpty {
                    continuation.resume(throwing: OCRError.noTextFound)
                } else {
                    continuation.resume(returning: text)
                }
            }

            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["de-DE", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private func recognizeTextFromPDF(url: URL) async throws -> String {
        guard let document = PDFDocument(url: url) else {
            throw OCRError.unreadableDocument
        }

        var combinedText = ""

        for pageIndex in 0 ..< document.pageCount {
            guard let page = document.page(at: pageIndex) else { continue }
            let pageRect = page.bounds(for: .mediaBox)
            let renderer = UIGraphicsImageRenderer(size: pageRect.size)

            let image = renderer.image { context in
                UIColor.white.setFill()
                context.fill(pageRect)
                context.cgContext.translateBy(x: 0, y: pageRect.size.height)
                context.cgContext.scaleBy(x: 1, y: -1)
                page.draw(with: .mediaBox, to: context.cgContext)
            }

            let pageText = try await recognizeText(from: image)
            combinedText.append(pageText)
            combinedText.append("\n")
        }

        if combinedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw OCRError.noTextFound
        }

        return combinedText
    }
}
