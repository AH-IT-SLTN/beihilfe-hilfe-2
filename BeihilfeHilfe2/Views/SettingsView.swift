import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [AppSettings]

    @State private var thresholdText = "250,00"
    @State private var showFolderPicker = false
    @State private var errorMessage: String?

    private let bundleManager = UploadBundleManager()

    private var settings: AppSettings {
        if let existing = settingsList.first {
            return existing
        }
        let created = AppSettings()
        modelContext.insert(created)
        return created
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Upload-Schwelle") {
                    HStack {
                        Text("Schwellenwert")
                        Spacer()
                        TextField("250,00", text: $thresholdText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 120)
                        Text("€")
                    }

                    Toggle("Automatisch Pakete erstellen", isOn: Binding(
                        get: { settings.autoBundleEnabled },
                        set: { newValue in
                            settings.autoBundleEnabled = newValue
                            settings.updatedAt = Date()
                            saveSettings()
                        }
                    ))
                }

                Section("Ordner-Überwachung") {
                    if let folderName = settings.watchedFolderName {
                        Text("Ordner: \(folderName)")
                    } else {
                        Text("Kein Ordner ausgewählt")
                            .foregroundStyle(.secondary)
                    }

                    Button("Ordner in Dateien-App wählen") {
                        showFolderPicker = true
                    }
                }

                Section("Info") {
                    LabeledContent("App", value: "Beihilfe Hilfe 2.0")
                    LabeledContent("OCR", value: "Lokal (Vision Framework)")
                    LabeledContent("Transaktions-ID Format", value: "BH2-YYYYMMDD-XXXXXXXX")
                }
            }
            .readableContentWidth()
            .navigationTitle("Einstellungen")
            .onAppear {
                thresholdText = CurrencyFormatter.string(from: settings.thresholdAmount)
                    .replacingOccurrences(of: "€", with: "")
                    .trimmingCharacters(in: .whitespaces)
            }
            .onChange(of: thresholdText) { _, newValue in
                updateThreshold(from: newValue)
            }
            .sheet(isPresented: $showFolderPicker) {
                FolderPickerRepresentable { url in
                    saveWatchedFolder(url)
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

    private func updateThreshold(from text: String) {
        let normalized = text
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: ".")

        guard let decimal = Decimal(string: normalized) else { return }
        settings.thresholdCents = NSDecimalNumber(decimal: decimal).multiplying(by: 100).intValue
        settings.updatedAt = Date()
        saveSettings()
    }

    private func saveWatchedFolder(_ url: URL) {
        do {
            let bookmark = try url.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            settings.watchedFolderBookmarkData = bookmark
            settings.watchedFolderName = url.lastPathComponent
            settings.updatedAt = Date()
            saveSettings()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func saveSettings() {
        do {
            try modelContext.save()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
