import SwiftUI
import SwiftData

/// Reviews a bundle and submits it directly to eBeihilfe (beta).
struct EBeihilfeSubmissionView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var bundle: UploadBundle
    @Bindable var settings: AppSettings

    @State private var phase: Phase = .review
    @State private var submissionTask: Task<Void, Never>?
    /// Set when the live portal configuration could not be loaded and a stored copy awaits acknowledgement.
    @State private var configurationFallback: EBeihilfeClient.ResolvedConfiguration?

    /// The portal only accepts submissions from this amount on.
    private static let minimumCents = 25_000

    private enum Phase: Equatable {
        case review
        case running(String, fraction: Double?)
        case succeeded(antragsID: String)
        case failed(String)
    }

    private let importService = DocumentImportService()
    private let bundleManager = UploadBundleManager()

    private var invoices: [MedicalInvoice] {
        bundle.invoices.sorted { $0.createdAt < $1.createdAt }
    }

    private var roundedEuros: Int {
        EBeihilfeMetadata.roundedEuros(fromCents: bundle.totalAmountCents)
    }

    private var credentials: EBeihilfeCredentials? {
        CredentialStore.load().flatMap { $0.isComplete ? $0 : nil }
    }

    private var isRunning: Bool {
        if case .running = phase { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            Form {
                switch phase {
                case .review, .failed:
                    reviewSections
                case .running(let step, let fraction):
                    Section {
                        VStack(alignment: .leading, spacing: 12) {
                            if let fraction {
                                ProgressView(value: fraction)
                            } else {
                                ProgressView()
                            }
                            Text(step)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 8)
                    } footer: {
                        Text("Bitte die App geöffnet lassen, bis alle Seiten übertragen sind.")
                    }
                case .succeeded(let antragsID):
                    Section {
                        Label("Antrag eingereicht", systemImage: "checkmark.seal.fill")
                            .font(.headline)
                            .foregroundStyle(.green)
                        LabeledContent("Antrags-ID") {
                            Text(antragsID)
                                .font(.footnote.monospaced())
                                .textSelection(.enabled)
                        }
                    } footer: {
                        Text("Das Paket wurde als hochgeladen markiert und archiviert. Den Bearbeitungsstand siehst du im eBeihilfe-Portal oder in der eBeihilfe-App.")
                    }
                }
            }
            .navigationTitle("An eBeihilfe senden")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if isRunning {
                        Button("Abbrechen", role: .cancel) {
                            submissionTask?.cancel()
                        }
                    } else {
                        Button(phase == .review ? "Abbrechen" : "Schließen") {
                            dismiss()
                        }
                    }
                }
            }
            .interactiveDismissDisabled(isRunning)
            .alert(
                "eBeihilfe-Portal nicht erreichbar",
                isPresented: Binding(
                    get: { configurationFallback != nil },
                    set: { if !$0 { configurationFallback = nil } }
                ),
                presenting: configurationFallback
            ) { fallback in
                Button("Verstanden") {
                    runSubmission(with: fallback.configuration)
                }
                Button("Abbrechen", role: .cancel) {
                    phase = .review
                }
            } message: { fallback in
                Text(fallback.warning ?? "")
            }
        }
    }

    @ViewBuilder
    private var reviewSections: some View {
        if case .failed(let message) = phase {
            Section {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
            }
        }

        Section {
            LabeledContent("Antragsart", value: settings.antragsArt.displayName)
            if settings.antragsArt == .kurzantrag {
                LabeledContent("Anzahl Belege", value: "\(invoices.count)")
                LabeledContent("Gesamtbetrag ca.", value: "\(roundedEuros) €")
            }
            LabeledContent("Seiten", value: "werden beim Senden erzeugt")
        } header: {
            Text("Antrag")
        } footer: {
            Text("Summe \(CurrencyFormatter.string(from: bundle.totalAmount)), auf ganze Euro gerundet. Antragsart und weitere Angaben änderst du im eBeihilfe-Profil in den Einstellungen.")
        }

        if !warnings.isEmpty {
            Section("Hinweise") {
                ForEach(warnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.circle")
                        .foregroundStyle(.orange)
                }
            }
        }

        Section {
            Button {
                startSubmission()
            } label: {
                Label("Jetzt verbindlich einreichen", systemImage: "paperplane.fill")
            }
            .primaryActionButton()
            .disabled(credentials == nil || invoices.isEmpty)
            .listRowBackground(Color.clear)
        } footer: {
            if credentials == nil {
                Text("Bitte zuerst Dienstnummer, Passwort und ggf. PIN im eBeihilfe-Profil hinterlegen.")
            } else {
                Text("Mit dem Einreichen versicherst du die Richtigkeit und Vollständigkeit der Angaben, wie im eBeihilfe-Portal.")
            }
        }
    }

    private var warnings: [String] {
        var result: [String] = []
        if bundle.totalAmountCents < Self.minimumCents {
            result.append("Die Beihilfestelle nimmt Anträge erst ab 250,00 € an.")
        }
        let missingAmounts = invoices.filter { $0.amountCents == 0 }.count
        if missingAmounts > 0 {
            result.append("\(missingAmounts) Rechnung(en) ohne Betrag – die Summe ist dadurch zu niedrig.")
        }
        if settings.antragsArt == .langantrag {
            result.append("Langantrag: Der ausgefüllte Langantrag muss als erster Beleg im Paket liegen.")
        }
        return result
    }

    // MARK: Submission

    /// Loads the portal configuration first; a stored copy is only used after the user acknowledged it.
    private func startSubmission() {
        submissionTask = Task {
            phase = .running("Verbindung zu eBeihilfe wird vorbereitet…", fraction: nil)
            do {
                let resolved = try await EBeihilfeClient.resolveConfiguration()
                if resolved.warning != nil {
                    configurationFallback = resolved
                } else {
                    runSubmission(with: resolved.configuration)
                }
            } catch is CancellationError {
                phase = .failed("Abgebrochen. Es wurde nichts eingereicht.")
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    private func runSubmission(with configuration: EBeihilfeClient.Configuration) {
        guard let credentials else {
            phase = .review
            return
        }

        let fileURLs = invoices.map { importService.resolvedURL(for: $0) }
        guard !fileURLs.contains(where: { $0 == nil }) else {
            phase = .failed("Mindestens eine Rechnungsdatei fehlt auf dem Gerät.")
            return
        }

        let antragsArt = settings.antragsArt
        let receivesPension = settings.receivesPension
        let rentenMitteilung = settings.rentenMitteilung
        let pensionRecipientSince = settings.pensionRecipientSince
        let objectsToTelework = settings.objectsToTelework
        let totalEuros = roundedEuros
        let documentCount = invoices.count

        submissionTask = Task {
            let client = EBeihilfeClient(configuration: configuration)
            do {
                phase = .running("Seiten werden vorbereitet…", fraction: nil)
                let belege = try await Task.detached(priority: .userInitiated) {
                    try fileURLs.compactMap { $0 }.map { url in
                        EBeihilfeClient.Beleg(pages: try SubmissionPageRenderer.pages(for: url))
                    }
                }.value

                phase = .running("Anmeldung bei eBeihilfe…", fraction: nil)
                try await client.login(credentials)
                let stammdaten = try await client.stammdaten()

                let metadata = EBeihilfeMetadata(
                    antragsArt: antragsArt,
                    stammdaten: stammdaten,
                    receivesPension: receivesPension,
                    rentenMitteilung: rentenMitteilung,
                    pensionRecipientSince: pensionRecipientSince,
                    objectsToTelework: objectsToTelework,
                    totalEuros: totalEuros,
                    documentCount: documentCount
                )

                let result = try await client.submit(belege: belege, metadata: metadata) { progress in
                    Task { @MainActor in
                        // Updates hop to the main actor asynchronously; never overwrite a final state.
                        if case .running = phase {
                            phase = Self.phase(for: progress)
                        }
                    }
                }
                await client.logout()
                finish(with: result)
            } catch is CancellationError {
                await client.logout()
                phase = .failed("Abgebrochen. Es wurde nichts eingereicht.")
            } catch {
                await client.logout()
                phase = .failed(error.localizedDescription)
            }
        }
    }

    private static func phase(for progress: EBeihilfeClient.Progress) -> Phase {
        switch progress {
        case .loggingIn:
            .running("Anmeldung bei eBeihilfe…", fraction: nil)
        case .creatingApplication:
            .running("Antrag wird angelegt…", fraction: 0)
        case .uploadingPage(let current, let total):
            .running("Seite \(current) von \(total) wird verschlüsselt und gesendet…", fraction: Double(current - 1) / Double(total))
        case .finishing:
            .running("Antrag wird abgeschlossen…", fraction: 1)
        }
    }

    private func finish(with result: EBeihilfeClient.SubmissionResult) {
        let note = "eBeihilfe-Antrag \(result.antragsID) (\(result.belegeCount) Belege, \(result.pagesCount) Seiten)"
        bundle.notes = [bundle.notes, note].compactMap { $0 }.joined(separator: "\n")

        do {
            try bundleManager.markBundleAsUploaded(bundle, in: modelContext)
            phase = .succeeded(antragsID: result.antragsID)
        } catch {
            phase = .failed("Eingereicht (ID \(result.antragsID)), aber das Paket konnte nicht archiviert werden: \(error.localizedDescription)")
        }
    }
}
