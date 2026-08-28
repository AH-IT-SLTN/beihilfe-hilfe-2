import SwiftUI
import SwiftData

struct InvoicesListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MedicalInvoice.createdAt, order: .reverse)
    private var invoices: [MedicalInvoice]

    @State private var showDocumentPicker = false
    @State private var errorMessage: String?

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()

    var body: some View {
        NavigationStack {
            Group {
                if invoices.isEmpty {
                    ContentUnavailableView(
                        "Keine Rechnungen",
                        systemImage: "doc.text",
                        description: Text("Importiere medizinische Rechnungen aus der Dateien-App.")
                    )
                } else {
                    List(invoices) { invoice in
                        NavigationLink {
                            InvoiceDetailView(invoice: invoice)
                        } label: {
                            InvoiceRowView(invoice: invoice)
                        }
                    }
                }
            }
            .navigationTitle("Rechnungen")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showDocumentPicker = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showDocumentPicker) {
                DocumentPickerRepresentable { urls in
                    Task { await importURLs(urls) }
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
    }

    private func importURLs(_ urls: [URL]) async {
        do {
            _ = try await importService.importDocuments(
                from: urls,
                into: modelContext,
                bundleManager: bundleManager
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct InvoiceRowView: View {
    let invoice: MedicalInvoice

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(invoice.fileName)
                .font(.headline)
            HStack {
                if let provider = invoice.providerName {
                    Text(provider)
                }
                Spacer()
                Text(CurrencyFormatter.string(from: invoice.amount))
                    .font(.subheadline.bold())
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(invoice.status.displayName)
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(statusColor.opacity(0.15), in: Capsule())
        }
        .padding(.vertical, 4)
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
