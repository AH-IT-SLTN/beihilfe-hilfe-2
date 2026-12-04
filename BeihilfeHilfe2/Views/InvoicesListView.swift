import SwiftUI
import SwiftData
import UIKit

struct InvoicesListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Query(sort: \MedicalInvoice.createdAt, order: .reverse)
    private var invoices: [MedicalInvoice]

    @State private var showImportMenu = false
    @State private var showDocumentPicker = false
    @State private var showCameraPicker = false
    @State private var showPhotoLibraryPicker = false
    @State private var errorMessage: String?
    @State private var importNotice: String?
    @State private var invoiceToDelete: MedicalInvoice?
    @State private var selectedInvoice: MedicalInvoice?
    @State private var navigateToInvoice = false

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()

    var body: some View {
        NavigationStack {
            Group {
                if invoices.isEmpty {
                    ContentUnavailableView {
                        Label("Keine Rechnungen", systemImage: "doc.text")
                    } description: {
                        Text("Importiere Rechnungen per Kamera, Fotos oder Dateien.")
                    } actions: {
                        Button("Rechnung importieren") {
                            showImportMenu = true
                        }
                        .primaryActionButton()
                        .padding(.horizontal)
                    }
                } else {
                    List(invoices) { invoice in
                        NavigationLink {
                            InvoiceDetailView(invoice: invoice)
                        } label: {
                            InvoiceRowView(
                                invoice: invoice,
                                isLikelyDuplicate: likelyDuplicateIDs.contains(invoice.id)
                            )
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                invoiceToDelete = invoice
                            } label: {
                                Label("Löschen", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .readableContentWidth()
            .navigationTitle("Rechnungen")
            .tint(AppTheme.primaryAction)
            .navigationDestination(isPresented: $navigateToInvoice) {
                if let selectedInvoice {
                    InvoiceDetailView(invoice: selectedInvoice)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showImportMenu = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .actionIconStyle(isActive: true)
                    }
                }
            }
            .sheet(isPresented: $showImportMenu) {
                ImportSourcePickerSheet(includesFolder: false, presenterSizeClass: horizontalSizeClass) { source in
                    handleImportSource(source)
                }
            }
            .sheet(isPresented: $showDocumentPicker) {
                DocumentPickerRepresentable { urls in
                    Task { await importURLs(urls) }
                }
            }
            .fullScreenCover(isPresented: $showCameraPicker) {
                CameraPickerRepresentable { image in
                    Task { await importImages([image], prefix: "kamera") }
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $showPhotoLibraryPicker) {
                PhotoLibraryPickerRepresentable { images in
                    Task { await importImages(images, prefix: "foto") }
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
            .alert("Import", isPresented: Binding(
                get: { importNotice != nil },
                set: { if !$0 { importNotice = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(importNotice ?? "")
            }
            .confirmationDialog(
                "Rechnung löschen?",
                isPresented: Binding(
                    get: { invoiceToDelete != nil },
                    set: { if !$0 { invoiceToDelete = nil } }
                ),
                titleVisibility: .visible,
                presenting: invoiceToDelete
            ) { invoice in
                Button("Löschen", role: .destructive) {
                    deleteInvoice(invoice)
                }
                Button("Abbrechen", role: .cancel) {}
            } message: { invoice in
                Text(deleteMessage(for: invoice))
            }
        }
    }

    /// Invoices that share provider, date and amount with another invoice — typically the same
    /// bill photographed or scanned twice, which the exact file comparison cannot catch.
    private var likelyDuplicateIDs: Set<UUID> {
        let candidates = invoices.filter { $0.amountCents > 0 && $0.invoiceDate != nil }
        let groups = Dictionary(grouping: candidates) { invoice in
            InvoiceDuplicateKey(
                provider: invoice.providerName?.lowercased() ?? "",
                day: Calendar.current.startOfDay(for: invoice.invoiceDate ?? .distantPast),
                amountCents: invoice.amountCents
            )
        }
        return Set(groups.values.filter { $0.count > 1 }.flatMap { $0.map(\.id) })
    }

    private func deleteMessage(for invoice: MedicalInvoice) -> String {
        switch invoice.status {
        case .pending:
            return "Die Rechnung und ihre gespeicherte Datei werden entfernt."
        case .bundled:
            return "Die Rechnung wird aus ihrem Paket entfernt. Fällt das Paket unter den Schwellenwert, wird es aufgelöst."
        case .uploaded, .archived:
            return "Diese Rechnung wurde bereits hochgeladen. Sie wird nur aus der App entfernt."
        }
    }

    private func deleteInvoice(_ invoice: MedicalInvoice) {
        do {
            try bundleManager.deleteInvoice(invoice, in: modelContext)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handleImportSource(_ source: ImportSource) {
        switch source {
        case .files:
            showDocumentPicker = true
        case .camera:
            guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
                errorMessage = "Kamera ist auf diesem Gerät nicht verfügbar."
                return
            }
            showCameraPicker = true
        case .photos:
            showPhotoLibraryPicker = true
        case .folder:
            break
        }
    }

    private func importURLs(_ urls: [URL]) async {
        do {
            let imported = try await importService.importDocuments(
                from: urls,
                into: modelContext,
                bundleManager: bundleManager
            )
            importNotice = importService.lastReport.summaryMessage
            openImportedInvoice(from: imported)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func importImages(_ images: [UIImage], prefix: String) async {
        guard !images.isEmpty else { return }

        do {
            let imported = try await importService.importImages(
                images,
                into: modelContext,
                bundleManager: bundleManager,
                prefix: prefix
            )
            importNotice = importService.lastReport.summaryMessage
            openImportedInvoice(from: imported)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Opens the detail view only for a single import so its OCR result can be checked;
    /// batch imports stay on the current screen.
    private func openImportedInvoice(from imported: [MedicalInvoice]) {
        guard imported.count == 1, let invoice = imported.first else { return }
        selectedInvoice = invoice
        navigateToInvoice = true
    }
}

private struct InvoiceDuplicateKey: Hashable {
    let provider: String
    let day: Date
    let amountCents: Int
}

struct InvoiceRowView: View {
    let invoice: MedicalInvoice
    var isLikelyDuplicate = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(invoice.providerName ?? invoice.fileName)
                .font(.headline)
            HStack {
                if let subtitle {
                    Text(subtitle)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(CurrencyFormatter.string(from: invoice.amount))
                        .font(.subheadline.bold())
                        .foregroundStyle(invoice.amountCents == 0 ? .orange : .primary)
                    if invoice.amountCents == 0 {
                        Text("Tippen zum Betrag eingeben")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                Text(invoice.status.displayName)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(statusColor.opacity(0.15), in: Capsule())

                if isLikelyDuplicate {
                    Label("Mögliches Duplikat", systemImage: "doc.on.doc")
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.red.opacity(0.12), in: Capsule())
                }
            }
        }
        .padding(.vertical, 4)
    }

    /// Invoice date when recognized; falls back to the file name when the provider is the title.
    private var subtitle: String? {
        if let date = invoice.invoiceDate {
            return date.formatted(date: .abbreviated, time: .omitted)
        }
        return invoice.providerName == nil ? nil : invoice.fileName
    }

    private var statusColor: Color {
        switch invoice.status {
        case .pending: .orange
        case .bundled: .blue
        case .uploaded: .green
        case .archived: .gray
        }
    }
}
