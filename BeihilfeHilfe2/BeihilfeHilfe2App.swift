import SwiftUI
import SwiftData

@main
struct BeihilfeHilfe2App: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            MedicalInvoice.self,
            UploadBundle.self,
            AppSettings.self
        ])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false
        )
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
