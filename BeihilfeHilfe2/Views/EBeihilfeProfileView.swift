import SwiftUI
import SwiftData

/// Credentials and application defaults for direct submission to eBeihilfe.
struct EBeihilfeProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var settings: AppSettings

    @State private var personalNumber = ""
    @State private var password = ""
    @State private var pin = ""
    @State private var hasStoredCredentials = false
    @State private var isCheckingConnection = false
    @State private var connectionResult: String?
    @State private var errorMessage: String?
    /// Set when the live portal configuration could not be loaded and a stored copy awaits acknowledgement.
    @State private var configurationFallback: EBeihilfeClient.ResolvedConfiguration?

    @FocusState private var focusedField: Field?

    private enum Field {
        case personalNumber, password, pin
    }

    private var credentials: EBeihilfeCredentials {
        EBeihilfeCredentials(personalNumber: personalNumber, password: password, pin: pin)
    }

    var body: some View {
        Form {
            credentialsSection
            applicationSection

            if settings.antragsArt == .kurzantrag {
                pensionSection
                teleworkSection
            }
        }
        .readableContentWidth()
        .navigationTitle("eBeihilfe-Profil")
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") {
                    focusedField = nil
                }
                .fontWeight(.bold)
            }
        }
        .onAppear(perform: loadCredentials)
        .onChange(of: settings.antragsArtRaw) { _, _ in saveSettings() }
        .onChange(of: settings.receivesPension) { _, _ in saveSettings() }
        .onChange(of: settings.rentenMitteilungRaw) { _, _ in saveSettings() }
        .onChange(of: settings.pensionRecipientSince) { _, _ in saveSettings() }
        .onChange(of: settings.objectsToTelework) { _, _ in saveSettings() }
        .alert(
            "eBeihilfe-Portal nicht erreichbar",
            isPresented: Binding(
                get: { configurationFallback != nil },
                set: { if !$0 { configurationFallback = nil } }
            ),
            presenting: configurationFallback
        ) { fallback in
            Button("Verstanden") {
                Task { await runConnectionCheck(with: fallback.configuration) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: { fallback in
            Text(fallback.warning ?? "")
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

    // MARK: Sections

    private var credentialsSection: some View {
        Section {
            TextField("Dienstnummer (8 Ziffern)", text: $personalNumber)
                .keyboardType(.numberPad)
                .textContentType(.username)
                .focused($focusedField, equals: .personalNumber)
            SecureField("Passwort", text: $password)
                .textContentType(.password)
                .focused($focusedField, equals: .password)
            SecureField("PIN (6 Ziffern, falls vorhanden)", text: $pin)
                .keyboardType(.numberPad)
                .focused($focusedField, equals: .pin)

            Button {
                saveCredentials()
            } label: {
                Label("Zugangsdaten speichern", systemImage: "key.fill")
            }
            .disabled(!credentials.isComplete)

            Button {
                Task { await checkConnection() }
            } label: {
                if isCheckingConnection {
                    HStack {
                        ProgressView()
                        Text("Verbindung wird geprüft…")
                    }
                } else {
                    Label("Anmeldung prüfen", systemImage: "checkmark.shield")
                }
            }
            .disabled(!credentials.isComplete || isCheckingConnection)

            if let connectionResult {
                Label(connectionResult, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }

            if hasStoredCredentials {
                Button("Zugangsdaten löschen", role: .destructive) {
                    deleteCredentials()
                }
            }
        } header: {
            Text("Zugangsdaten")
        } footer: {
            Text(credentialsFooter)
        }
    }

    private var applicationSection: some View {
        Section {
            Picker("Antragsart", selection: $settings.antragsArt) {
                ForEach(AntragsArt.allCases) { art in
                    Text(art.displayName).tag(art)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Antragsart")
        } footer: {
            Text(settings.antragsArt.explanation)
        }
    }

    private var pensionSection: some View {
        Section {
            Toggle("Ich oder ein Angehöriger erhält eine Rente", isOn: $settings.receivesPension)

            if settings.receivesPension {
                Picker("Rentenmitteilung", selection: $settings.rentenMitteilung) {
                    ForEach(RentenMitteilung.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Toggle("Versorgungsempfänger/in", isOn: Binding(
                get: { settings.pensionRecipientSince != nil },
                set: { settings.pensionRecipientSince = $0 ? (settings.pensionRecipientSince ?? Date()) : nil }
            ))

            if let since = settings.pensionRecipientSince {
                DatePicker(
                    "Versorgungsempfänger/in seit",
                    selection: Binding(get: { since }, set: { settings.pensionRecipientSince = $0 }),
                    in: ...Date(),
                    displayedComponents: .date
                )
                .environment(\.locale, Locale(identifier: "de_DE"))
            }
        } header: {
            Text("Rente und Versorgung")
        } footer: {
            Text("Das Datum wird nur bei Ruhestandsbeamten mitgesendet.")
        }
    }

    private var teleworkSection: some View {
        Section {
            Toggle("Bearbeitung am häuslichen Arbeitsplatz widersprechen", isOn: $settings.objectsToTelework)
        } header: {
            Text("Telearbeit")
        } footer: {
            Text("Einige Beschäftigte der Beihilfestelle arbeiten teilweise zu Hause. Mit dem Widerspruch wird dein Antrag nur in der Dienststelle bearbeitet.")
        }
    }

    private var credentialsFooter: String {
        if !personalNumber.isEmpty, !EBeihilfeCredentials.isValidPersonalNumber(personalNumber) {
            return "Die Dienstnummer besteht aus genau 8 Ziffern."
        }
        if !pin.isEmpty, !EBeihilfeCredentials.isValidPIN(pin) {
            return "Die PIN besteht aus genau 6 Ziffern."
        }
        return "Die Zugangsdaten werden nur im Schlüsselbund dieses Geräts gespeichert und ausschließlich an ebeihilfe.hessen.de gesendet. Name, Geburtsdatum und E-Mail lädt die App beim Einreichen aus deinem eBeihilfe-Konto."
    }

    // MARK: Actions

    private func loadCredentials() {
        guard let stored = CredentialStore.load() else { return }
        personalNumber = stored.personalNumber
        password = stored.password
        pin = stored.pin
        hasStoredCredentials = true
    }

    private func saveCredentials() {
        do {
            try CredentialStore.save(credentials)
            hasStoredCredentials = true
            focusedField = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteCredentials() {
        CredentialStore.delete()
        personalNumber = ""
        password = ""
        pin = ""
        hasStoredCredentials = false
        connectionResult = nil
    }

    private func checkConnection() async {
        focusedField = nil
        connectionResult = nil
        isCheckingConnection = true

        let resolved: EBeihilfeClient.ResolvedConfiguration
        do {
            resolved = try await EBeihilfeClient.resolveConfiguration()
        } catch {
            isCheckingConnection = false
            errorMessage = error.localizedDescription
            return
        }

        if resolved.warning != nil {
            // Continue only after the user acknowledged the stored configuration.
            isCheckingConnection = false
            configurationFallback = resolved
            return
        }
        await runConnectionCheck(with: resolved.configuration)
    }

    private func runConnectionCheck(with configuration: EBeihilfeClient.Configuration) async {
        isCheckingConnection = true
        defer { isCheckingConnection = false }

        let client = EBeihilfeClient(configuration: configuration)
        do {
            try await client.login(credentials)
            let stammdaten = try await client.stammdaten()
            await client.logout()
            saveCredentials()
            connectionResult = stammdaten.fullName.isEmpty
                ? "Anmeldung erfolgreich"
                : "Angemeldet als \(stammdaten.fullName)"
        } catch {
            await client.logout()
            errorMessage = error.localizedDescription
        }
    }

    private func saveSettings() {
        settings.updatedAt = Date()
        do {
            try modelContext.save()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
