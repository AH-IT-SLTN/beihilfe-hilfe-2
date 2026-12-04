import SwiftUI
import SwiftData
import QuickLook
import UIKit

struct InvoiceDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var invoice: MedicalInvoice

    @State private var amountText = ""
    @State private var previewURL: URL?
    @State private var showPreview = false
    @State private var didSaveSuccessfully = false
    @State private var errorMessage: String?
    @State private var showDeleteConfirmation = false

    @FocusState private var isAmountFocused: Bool

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()

    private var parsedAmountCents: Int? {
        AmountParser.cents(from: amountText)
    }

    private var isArchived: Bool {
        invoice.status == .archived
    }

    private var canSave: Bool {
        guard !isArchived else { return false }
        guard let parsedAmountCents else { return false }
        return parsedAmountCents != invoice.amountCents
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Rechnungsbetrag")
                            .font(.headline)
                        Spacer()
                        TextField("0,00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.title3.bold())
                            .frame(maxWidth: 140)
                            .focused($isAmountFocused)
                            .disabled(isArchived)
                            .onChange(of: amountText) { _, _ in
                                didSaveSuccessfully = false
                            }
                        Text("€")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }

                    if invoice.amountCents == 0 {
                        Label("OCR konnte keinen Betrag erkennen — bitte manuell eingeben.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    if let parsedAmountCents, canSave {
                        Text("Neuer Betrag: \(CurrencyFormatter.string(fromCents: parsedAmountCents))")
                            .font(.subheadline)
                            .foregroundStyle(.orange)
                    } else if didSaveSuccessfully {
                        Label("Betrag gespeichert", systemImage: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.green)
                    }

                    Button {
                        saveAmount()
                    } label: {
                        Label("Betrag speichern", systemImage: "checkmark.circle.fill")
                    }
                    .primaryActionButton()
                    .disabled(!canSave)
                }
                .padding(.vertical, 4)
                .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            } header: {
                Text("Betrag")
            }

            Section("Dokument") {
                if let provider = invoice.providerName {
                    LabeledContent("Anbieter", value: provider)
                }

                if let invoiceDate = invoice.invoiceDate {
                    LabeledContent("Datum", value: invoiceDate.formatted(date: .long, time: .omitted))
                }

                LabeledContent("Status", value: invoice.status.displayName)

                if let bundle = invoice.uploadBundle {
                    LabeledContent("Transaktions-ID", value: bundle.transactionID)
                }

                LabeledContent("Dateiname") {
                    Text(invoice.fileName)
                        .font(.footnote)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Button {
                    previewURL = importService.resolvedURL(for: invoice)
                    showPreview = previewURL != nil
                } label: {
                    Label("Vorschau anzeigen", systemImage: "eye")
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
        .readableContentWidth()
        .navigationTitle("Rechnung")
        .tint(AppTheme.primaryAction)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) {
                    showDeleteConfirmation = true
                } label: {
                    Label("Löschen", systemImage: "trash")
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Speichern") {
                    saveAmount()
                }
                .fontWeight(.bold)
                .disabled(!canSave)
            }
        }
        .onAppear {
            amountText = AmountParser.editableString(fromCents: invoice.amountCents)
        }
        .confirmationDialog("Rechnung löschen?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                deleteInvoice()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text(invoice.uploadBundle == nil
                 ? "Die Rechnung und ihre gespeicherte Datei werden entfernt."
                 : "Die Rechnung wird auch aus ihrem Paket entfernt.")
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

    private func deleteInvoice() {
        do {
            try bundleManager.deleteInvoice(invoice, in: modelContext)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveAmount() {
        guard !isArchived else {
            errorMessage = "Diese Rechnung ist archiviert und kann nicht bearbeitet werden. Bitte zuerst aus dem Archiv holen."
            return
        }
        guard let parsedAmountCents, canSave else {
            errorMessage = "Bitte einen gültigen, geänderten Betrag eingeben (z. B. 87,60)."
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
            isAmountFocused = false
        } catch {
            errorMessage = error.localizedDescription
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
