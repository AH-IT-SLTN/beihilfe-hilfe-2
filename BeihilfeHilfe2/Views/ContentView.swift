import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Übersicht", systemImage: "chart.bar.doc.horizontal")
                }

            InvoicesListView()
                .tabItem {
                    Label("Rechnungen", systemImage: "doc.text")
                }

            UploadBundlesView()
                .tabItem {
                    Label("Uploads", systemImage: "tray.and.arrow.up")
                }

            ArchiveView()
                .tabItem {
                    Label("Archiv", systemImage: "archivebox")
                }

            SettingsView()
                .tabItem {
                    Label("Einstellungen", systemImage: "gearshape")
                }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [MedicalInvoice.self, UploadBundle.self, AppSettings.self], inMemory: true)
}
