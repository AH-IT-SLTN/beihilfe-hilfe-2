import SwiftUI
import SwiftData

struct UploadBundlesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(
        filter: #Predicate<UploadBundle> { $0.statusRaw == "ready" || $0.statusRaw == "uploaded" },
        sort: \UploadBundle.createdAt,
        order: .reverse
    )
    private var bundles: [UploadBundle]

    @State private var errorMessage: String?

    private let bundleManager = UploadBundleManager()

    var body: some View {
        NavigationStack {
            Group {
                if bundles.isEmpty {
                    ContentUnavailableView(
                        "Keine Upload-Aufgaben",
                        systemImage: "tray.and.arrow.up",
                        description: Text("Upload-Pakete werden automatisch erstellt, wenn die Schwelle erreicht ist.")
                    )
                } else {
                    List(bundles) { bundle in
                        NavigationLink {
                            UploadBundleDetailView(bundle: bundle)
                        } label: {
                            BundleRowView(bundle: bundle, showsCardBackground: false)
                        }
                    }
                }
            }
            .readableContentWidth()
            .navigationTitle("Upload-Aufgaben")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Paket erstellen") {
                        createBundleManually()
                    }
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

    private func createBundleManually() {
        do {
            if try bundleManager.createNextBundle(in: modelContext) == nil {
                errorMessage = "Schwelle noch nicht erreicht oder keine ausstehenden Rechnungen vorhanden."
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
