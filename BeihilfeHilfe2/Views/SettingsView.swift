import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [AppSettings]

    @State private var thresholdText = "250,00"
    @State private var showFolderPicker = false
    @State private var errorMessage: String?
    @State private var distributionChannel: DistributionChannel?

    @FocusState private var isThresholdFocused: Bool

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
                            .focused($isThresholdFocused)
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

                if let distributionChannel, distributionChannel.allowsBetaFeatures {
                    Section {
                        Toggle("Direkt an eBeihilfe einreichen", isOn: Binding(
                            get: { settings.serverSubmissionEnabled },
                            set: { newValue in
                                settings.serverSubmissionEnabled = newValue
                                settings.updatedAt = Date()
                                saveSettings()
                            }
                        ))

                        NavigationLink {
                            EBeihilfeProfileView(settings: settings)
                        } label: {
                            Label("eBeihilfe-Profil", systemImage: "person.text.rectangle")
                        }
                    } header: {
                        Text("Beta (\(distributionChannel.displayName))")
                    } footer: {
                        Text("Nur in Test-Versionen sichtbar. Pakete werden direkt an den Server der Beihilfestelle Hessen übertragen, statt sie zu teilen.")
                    }
                }

                Section("Info") {
                    LabeledContent("App", value: "Beihilfe Hilfe 2.0")
                    LabeledContent("Version", value: versionDescription)
                    LabeledContent("OCR", value: "Lokal (Vision Framework)")
                    LabeledContent("Transaktions-ID Format", value: "BH2-YYYYMMDD-XXXXXXXX")
                }
            }
            .readableContentWidth()
            .navigationTitle("Einstellungen")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                // The decimal pad has no return key on iPhone, so offer an explicit way to close it.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") {
                        isThresholdFocused = false
                    }
                    .fontWeight(.bold)
                }
            }
            .task {
                distributionChannel = await DistributionChannel.current()
            }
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

    /// Version, build and distribution channel, so testers can tell which build they run.
    private var versionDescription: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let channel = distributionChannel.map { " · \($0.displayName)" } ?? ""
        return "\(version) (\(build))\(channel)"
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
        // A bookmark for a folder picked in the Files app can only be created while access is active.
        let didStartAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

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
