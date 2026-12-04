import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    @State private var inboxMessage: String?

    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Übersicht", systemImage: "chart.bar.doc.horizontal.fill")
                }

            InvoicesListView()
                .tabItem {
                    Label("Rechnungen", systemImage: "doc.text.fill")
                }

            UploadBundlesView()
                .tabItem {
                    Label("Uploads", systemImage: "tray.and.arrow.up.fill")
                }

            ArchiveView()
                .tabItem {
                    Label("Archiv", systemImage: "archivebox.fill")
                }

            SettingsView()
                .tabItem {
                    Label("Einstellungen", systemImage: "gearshape.fill")
                }
        }
        .tint(AppTheme.primaryAction)
        .task {
            InboxService.shared.ensureFolderExists()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            // Files saved via "In Dateien sichern → Eingang" are picked up whenever the app comes to the front.
            guard phase == .active else { return }
            Task {
                let result = await InboxService.shared.importPendingFiles(into: modelContext)
                if let message = result.message {
                    inboxMessage = message
                }
            }
        }
        .alert("Eingang", isPresented: Binding(
            get: { inboxMessage != nil },
            set: { if !$0 { inboxMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(inboxMessage ?? "")
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [MedicalInvoice.self, UploadBundle.self, AppSettings.self], inMemory: true)
}
