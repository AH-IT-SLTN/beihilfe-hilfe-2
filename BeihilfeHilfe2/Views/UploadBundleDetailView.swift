import SwiftUI
import SwiftData

struct UploadBundleDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var bundle: UploadBundle

    @State private var showShareSheet = false
    @State private var shareItems: [Any] = []
    @State private var errorMessage: String?
    @State private var showMarkUploadedConfirmation = false

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()

    var body: some View {
        List {
            Section("Upload-Paket") {
                LabeledContent("Transaktions-ID", value: bundle.transactionID)
                LabeledContent("Status", value: bundle.status.displayName)
                LabeledContent("Summe", value: CurrencyFormatter.string(from: bundle.totalAmount))
                LabeledContent("Schwelle", value: CurrencyFormatter.string(fromCents: bundle.thresholdCents))
                LabeledContent("Erstellt", value: bundle.createdAt.formatted(date: .abbreviated, time: .shortened))

                if let uploadedAt = bundle.uploadedAt {
                    LabeledContent("Hochgeladen", value: uploadedAt.formatted(date: .abbreviated, time: .shortened))
                }

                if let archivedAt = bundle.archivedAt {
                    LabeledContent("Archiviert", value: archivedAt.formatted(date: .abbreviated, time: .shortened))
                }
            }

            Section("Dokumente (\(bundle.invoices.count))") {
                ForEach(bundle.invoices) { invoice in
                    NavigationLink {
                        InvoiceDetailView(invoice: invoice)
                    } label: {
                        InvoiceRowView(invoice: invoice)
                    }
                }
            }

            if bundle.status == .ready {
                Section("Aktionen") {
                    Button {
                        prepareShare()
                    } label: {
                        Label("An eBeihilfe / Portal teilen", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        showMarkUploadedConfirmation = true
                    } label: {
                        Label("Als hochgeladen markieren & archivieren", systemImage: "checkmark.circle")
                    }
                }
            }
        }
        .navigationTitle("Upload-Paket")
        .sheet(isPresented: $showShareSheet) {
            ActivityView(activityItems: shareItems)
        }
        .confirmationDialog(
            "Upload abschließen?",
            isPresented: $showMarkUploadedConfirmation,
            titleVisibility: .visible
        ) {
            Button("Als hochgeladen markieren") {
                markAsUploaded()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Das Paket \(bundle.transactionID) wird archiviert.")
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

    private func prepareShare() {
        let fileURLs = importService.fileURLs(for: bundle)
        guard !fileURLs.isEmpty else {
            errorMessage = "Keine Dateien zum Teilen gefunden."
            return
        }

        let summary = """
        Beihilfe Hilfe 2.0 Upload
        Transaktions-ID: \(bundle.transactionID)
        Summe: \(CurrencyFormatter.string(from: bundle.totalAmount))
        Dokumente: \(bundle.invoices.count)
        """

        shareItems = [summary] + fileURLs
        showShareSheet = true
    }

    private func markAsUploaded() {
        do {
            try bundleManager.markBundleAsUploaded(bundle, in: modelContext)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
