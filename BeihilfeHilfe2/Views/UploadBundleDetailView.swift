import SwiftUI
import SwiftData

struct UploadBundleDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var bundle: UploadBundle
    @Query private var settingsList: [AppSettings]

    @State private var sharePayload: SharePayload?
    @State private var isPreparingShare = false
    @State private var errorMessage: String?
    @State private var showMarkUploadedConfirmation = false
    @State private var showUnarchiveConfirmation = false
    @State private var showSubmission = false
    @State private var distributionChannel: DistributionChannel?

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()
    private let shareService = SharePreparationService()

    private var canShare: Bool {
        bundle.status == .ready && !bundle.invoices.isEmpty && !isPreparingShare
    }

    /// Direct submission is a beta feature: enabled in settings and only in TestFlight/Xcode builds.
    private var canSubmitDirectly: Bool {
        guard let settings = settingsList.first, settings.serverSubmissionEnabled else { return false }
        return distributionChannel?.allowsBetaFeatures == true
    }

    private var canUnarchive: Bool {
        bundle.status == .archived
    }

    /// Documents in import order; the relationship array itself has no stable order.
    private var sortedInvoices: [MedicalInvoice] {
        bundle.invoices.sorted { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        List {
            Section("Details") {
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
                ForEach(sortedInvoices) { invoice in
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
                        if canSubmitDirectly {
                            Button {
                                showSubmission = true
                            } label: {
                                Label("Direkt an eBeihilfe senden", systemImage: "paperplane.fill")
                            }
                            .primaryActionButton()
                            .disabled(bundle.invoices.isEmpty)
                        }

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
                            Label("Hochgeladen & archivieren", systemImage: "checkmark.circle.fill")
                        }
                        .secondaryActionButton()
                        // Attached to the button so the iPad popover points at it.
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
                            Text("Das Paket kommt ins Archiv.")
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                } header: {
                    Text("Aktionen")
                }
            }

            if bundle.status == .archived {
                Section {
                    VStack(spacing: 12) {
                        Button {
                            showUnarchiveConfirmation = true
                        } label: {
                            Label("Aus Archiv holen", systemImage: "arrow.uturn.backward.circle.fill")
                        }
                        .secondaryActionButton()
                        .disabled(!canUnarchive)
                        .confirmationDialog(
                            "Aus Archiv holen?",
                            isPresented: $showUnarchiveConfirmation,
                            titleVisibility: .visible
                        ) {
                            Button("Aus Archiv holen") {
                                unarchive()
                            }
                            Button("Abbrechen", role: .cancel) {}
                        } message: {
                            Text("Rechnungen sind danach wieder bearbeitbar.")
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                } header: {
                    Text("Aktionen")
                }
            }
        }
        .readableContentWidth()
        .navigationTitle("Upload-Paket")
        .tint(AppTheme.primaryAction)
        .task {
            distributionChannel = await DistributionChannel.current()
        }
        .sheet(isPresented: $showSubmission) {
            if let settings = settingsList.first {
                EBeihilfeSubmissionView(bundle: bundle, settings: settings)
            }
        }
        .sheet(item: $sharePayload, onDismiss: {
            sharePayload?.cleanup()
            sharePayload = nil
        }) { payload in
            ActivityView(activityItems: payload.items) {
                payload.cleanup()
                sharePayload = nil
            }
            .ignoresSafeArea()
            .presentationDetents([.medium, .large])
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

    private func unarchive() {
        do {
            try bundleManager.unarchiveBundle(bundle, in: modelContext)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
