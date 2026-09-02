import SwiftUI
import SwiftData

struct UploadBundleDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var bundle: UploadBundle

    @State private var sharePayload: SharePayload?
    @State private var isPreparingShare = false
    @State private var errorMessage: String?
    @State private var showMarkUploadedConfirmation = false

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()
    private let shareService = SharePreparationService()

    private var canShare: Bool {
        bundle.status == .ready && !bundle.invoices.isEmpty && !isPreparingShare
    }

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
                Section {
                    VStack(spacing: 12) {
                        Button {
                            Task { await prepareShare() }
                        } label: {
                            if isPreparingShare {
                                Label("Export wird vorbereitet…", systemImage: "hourglass")
                            } else {
                                Label("An eBeihilfe / Portal teilen", systemImage: "square.and.arrow.up.fill")
                            }
                        }
                        .primaryActionButton()
                        .disabled(!canShare)

                        Button {
                            showMarkUploadedConfirmation = true
                        } label: {
                            Label("Als hochgeladen markieren & archivieren", systemImage: "checkmark.circle.fill")
                        }
                        .secondaryActionButton()
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                } header: {
                    Text("Aktionen")
                }
            }
        }
        .navigationTitle("Upload-Paket")
        .tint(AppTheme.primaryAction)
        .sheet(item: $sharePayload, onDismiss: {
            sharePayload?.cleanup()
            sharePayload = nil
        }) { payload in
            ActivityView(activityItems: payload.items) {
                payload.cleanup()
                sharePayload = nil
            }
            .ignoresSafeArea()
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

    private func prepareShare() async {
        isPreparingShare = true
        defer { isPreparingShare = false }

        do {
            let payload = try shareService.prepareBundleShare(
                for: bundle,
                importService: importService
            )
            sharePayload = payload
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func markAsUploaded() {
        do {
            try bundleManager.markBundleAsUploaded(bundle, in: modelContext)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
