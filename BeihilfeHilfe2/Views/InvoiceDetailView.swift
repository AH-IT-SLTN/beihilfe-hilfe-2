import SwiftUI
import SwiftData
import QuickLook
import UIKit

struct InvoiceDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var invoice: MedicalInvoice

    @State private var amountText = ""
    @State private var previewURL: URL?
    @State private var showPreview = false
    @State private var errorMessage: String?
    @State private var didSaveSuccessfully = false

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()

    private var parsedAmountCents: Int? {
        AmountParser.cents(from: amountText)
    }

    private var hasUnsavedChanges: Bool {
        guard let parsedAmountCents else { return false }
        return parsedAmountCents != invoice.amountCents
    }

    private var canSave: Bool {
        hasUnsavedChanges && parsedAmountCents != nil
    }

    var body: some View {
        List {
            Section("Betrag") {
                HStack {
                    Text("Rechnungsbetrag")
                    Spacer()
                    TextField("0,00", text: $amountText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 120)
                    Text("€")
                        .foregroundStyle(.secondary)
                }

                if amountText.isEmpty || parsedAmountCents == nil {
                    Text("Bitte einen gültigen Betrag eingeben, z. B. 87,60")
                        .font(.caption)
                        .foregroundStyle(.red)
                } else if hasUnsavedChanges {
                    Text("Ungespeicherte Änderung: \(CurrencyFormatter.string(fromCents: parsedAmountCents ?? 0))")
                        .font(.caption)
                        .foregroundStyle(.orange)
                } else if didSaveSuccessfully {
                    Text("Betrag gespeichert")
                        .font(.caption)
                        .foregroundStyle(.green)
                }

                if invoice.status == .pending {
                    Text("Korrekturen wirken sich auf ausstehende Upload-Pakete aus.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if invoice.uploadBundle != nil {
                    Text("Das zugehörige Upload-Paket wird automatisch neu berechnet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Dokument") {
                LabeledContent("Dateiname", value: invoice.fileName)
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
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") {
                    hideKeyboard()
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button("Speichern") {
                    saveAmount()
                }
                .disabled(!canSave)
            }
        }
        .onAppear {
            amountText = AmountParser.editableString(fromCents: invoice.amountCents)
        }
        .sheet(isPresented: $showPreview) {
            if let previewURL {
                QuickLookPreview(url: previewURL)
            }
        }
        .alert("Fehler", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func saveAmount() {
        guard let parsedAmountCents else {
            errorMessage = "Bitte einen gültigen Betrag eingeben."
            return
        }

        do {
            try bundleManager.updateInvoiceAmount(
                invoice,
                amountCents: parsedAmountCents,
                in: modelContext
            )
            amountText = AmountParser.editableString(fromCents: invoice.amountCents)
            didSaveSuccessfully = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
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
