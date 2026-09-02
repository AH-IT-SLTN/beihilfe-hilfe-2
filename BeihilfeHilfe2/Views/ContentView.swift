import SwiftUI
import SwiftData

struct ContentView: View {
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
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [MedicalInvoice.self, UploadBundle.self, AppSettings.self], inMemory: true)
}
