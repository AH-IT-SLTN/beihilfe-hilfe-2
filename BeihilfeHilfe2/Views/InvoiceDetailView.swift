import SwiftUI
import SwiftData
import QuickLook

struct InvoiceDetailView: View {
    @Bindable var invoice: MedicalInvoice

    @State private var previewURL: URL?
    @State private var showPreview = false

    private let importService = DocumentImportService()

    var body: some View {
        List {
            Section("Dokument") {
                LabeledContent("Dateiname", value: invoice.fileName)
                LabeledContent("Betrag", value: CurrencyFormatter.string(from: invoice.amount))
                LabeledContent("Status", value: invoice.status.displayName)

                if let provider = invoice.providerName {
                    LabeledContent("Anbieter", value: provider)
                }

                if let invoiceDate = invoice.invoiceDate {
                    LabeledContent("Datum", value: invoiceDate.formatted(date: .long, time: .omitted))
                }

                if let bundle = invoice.uploadBundle {
                    LabeledContent("Transaktions-ID", value: bundle.transactionID)
                }

                Button("Vorschau anzeigen") {
                    previewURL = importService.resolvedURL(for: invoice)
                    showPreview = previewURL != nil
                }
            }

            if let ocrText = invoice.ocrText, !ocrText.isEmpty {
                Section("Erkannter Text (OCR)") {
                    Text(ocrText)
                        .font(.caption)
                        .textSelection(.enabled)
                }
            }
        }
        .navigationTitle("Rechnung")
        .sheet(isPresented: $showPreview) {
            if let previewURL {
                QuickLookPreview(url: previewURL)
            }
        }
    }
}

struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL

        init(url: URL) {
            self.url = url
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}
