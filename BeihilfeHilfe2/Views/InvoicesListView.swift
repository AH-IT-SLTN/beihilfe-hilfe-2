import SwiftUI
import SwiftData

struct InvoicesListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \MedicalInvoice.createdAt, order: .reverse)
    private var invoices: [MedicalInvoice]

    @State private var showImportMenu = false
    @State private var showDocumentPicker = false
    @State private var showCameraPicker = false
    @State private var showPhotoLibraryPicker = false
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
                        description: Text("Importiere Rechnungen per Kamera, Fotos oder Dateien.")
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
                        showImportMenu = true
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
            .importSourceDialog(isPresented: $showImportMenu) { source in
                handleImportSource(source)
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
            _ = try await importService.importDocuments(
                from: urls,
                into: modelContext,
                bundleManager: bundleManager
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func importImages(_ images: [UIImage], prefix: String) async {
        guard !images.isEmpty else { return }

        do {
            _ = try await importService.importImages(
                images,
                into: modelContext,
                bundleManager: bundleManager,
                prefix: prefix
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
                VStack(alignment: .trailing, spacing: 2) {
                    Text(CurrencyFormatter.string(from: invoice.amount))
                        .font(.subheadline.bold())
                    if invoice.amountCents == 0 {
                        Text("Betrag bearbeiten")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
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
