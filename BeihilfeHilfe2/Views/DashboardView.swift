import SwiftUI
import SwiftData
import UIKit

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<MedicalInvoice> { $0.statusRaw == "pending" })
    private var pendingInvoices: [MedicalInvoice]
    @Query(filter: #Predicate<UploadBundle> { $0.statusRaw == "ready" })
    private var readyBundles: [UploadBundle]
    @Query private var settingsList: [AppSettings]

    @State private var isImporting = false
    @State private var isScanningFolder = false
    @State private var errorMessage: String?
    @State private var showImportMenu = false
    @State private var showDocumentPicker = false
    @State private var showFolderPicker = false
    @State private var showCameraPicker = false
    @State private var showPhotoLibraryPicker = false
    @State private var selectedInvoice: MedicalInvoice?
    @State private var navigateToInvoice = false

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()

    private var settings: AppSettings? { settingsList.first }
    private var thresholdCents: Int { settings?.thresholdCents ?? 25_000 }
    private var pendingTotalCents: Int { pendingInvoices.reduce(0) { $0 + $1.amountCents } }
    private var progress: Double {
        guard thresholdCents > 0 else { return 0 }
        return min(Double(pendingTotalCents) / Double(thresholdCents), 1.0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    progressCard
                    quickActions
                    readyBundlesSection
                }
                .padding()
            }
            .navigationTitle("Beihilfe Hilfe 2.0")
            .tint(AppTheme.primaryAction)
            .navigationDestination(isPresented: $navigateToInvoice) {
                if let selectedInvoice {
                    InvoiceDetailView(invoice: selectedInvoice)
                }
            }
            .sheet(isPresented: $showImportMenu) {
                ImportSourcePickerSheet(includesFolder: true) { source in
                    handleImportSource(source)
                }
            }
            .sheet(isPresented: $showDocumentPicker) {
                DocumentPickerRepresentable { urls in
                    Task { await importURLs(urls) }
                }
            }
            .sheet(isPresented: $showFolderPicker) {
                FolderPickerRepresentable { url in
                    Task { await importFolder(url) }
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
        }
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Fortschritt zum nächsten Upload")
                .font(.headline)

            ProgressView(value: progress)
                .tint(progress >= 1 ? .green : AppTheme.primaryAction)

            HStack {
                Text("\(CurrencyFormatter.string(fromCents: pendingTotalCents)) gesammelt")
                Spacer()
                Text("Ziel: \(CurrencyFormatter.string(fromCents: thresholdCents))")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text("\(pendingInvoices.count) ausstehende Rechnung(en)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var quickActions: some View {
        VStack(spacing: 12) {
            Button {
                showImportMenu = true
            } label: {
                Label(
                    isImporting ? "Import läuft…" : "Rechnung importieren",
                    systemImage: "plus.circle.fill"
                )
            }
            .primaryActionButton()
            .disabled(isImporting)

            Button {
                Task { await scanWatchedFolder() }
            } label: {
                Label(
                    isScanningFolder ? "Ordner wird gescannt…" : "Überwachten Ordner scannen",
                    systemImage: "arrow.triangle.2.circlepath"
                )
            }
            .secondaryActionButton()
            .disabled(isScanningFolder || settings?.watchedFolderBookmarkData == nil)
        }
    }

    private var readyBundlesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Bereite Upload-Pakete")
                .font(.headline)

            if readyBundles.isEmpty {
                Text("Noch keine Upload-Aufgaben. Sammle Rechnungen bis die Schwelle erreicht ist.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(readyBundles) { bundle in
                    NavigationLink {
                        UploadBundleDetailView(bundle: bundle)
                    } label: {
                        BundleRowView(bundle: bundle)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func handleImportSource(_ source: ImportSource) {
        switch source {
        case .files:
            showDocumentPicker = true
        case .folder:
            showFolderPicker = true
        case .camera:
            guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
                errorMessage = "Kamera ist auf diesem Gerät nicht verfügbar."
                return
            }
            showCameraPicker = true
        case .photos:
            showPhotoLibraryPicker = true
        }
    }

    private func importURLs(_ urls: [URL]) async {
        guard !urls.isEmpty else { return }
        isImporting = true
        defer { isImporting = false }

        do {
            let imported = try await importService.importDocuments(
                from: urls,
                into: modelContext,
                bundleManager: bundleManager
            )
            openImportedInvoice(from: imported)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func importImages(_ images: [UIImage], prefix: String) async {
        guard !images.isEmpty else { return }
        isImporting = true
        defer { isImporting = false }

        do {
            let imported = try await importService.importImages(
                images,
                into: modelContext,
                bundleManager: bundleManager,
                prefix: prefix
            )
            openImportedInvoice(from: imported)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func importFolder(_ url: URL) async {
        isImporting = true
        defer { isImporting = false }

        do {
            let imported = try await importService.importFolder(
                folderURL: url,
                into: modelContext,
                bundleManager: bundleManager
            )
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

    private func scanWatchedFolder() async {
        isScanningFolder = true
        defer { isScanningFolder = false }

        do {
            let imported = try await FolderWatcher.shared.scanWatchedFolder(in: modelContext)
            openImportedInvoice(from: imported)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct BundleRowView: View {
    let bundle: UploadBundle

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(bundle.transactionID)
                    .font(.subheadline.monospaced())
                Text("\(bundle.invoices.count) Dokument(e) · \(CurrencyFormatter.string(from: bundle.totalAmount))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(bundle.status.displayName)
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.blue.opacity(0.15), in: Capsule())
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}
