import SwiftUI
import SwiftData

struct EditableAmountSection: View {
    @Environment(\.modelContext) private var modelContext

    @Bindable var invoice: MedicalInvoice
    @Binding var amountText: String

    @State private var hasEdited = false
    @State private var didSaveSuccessfully = false
    @State private var errorMessage: String?

    private let bundleManager = UploadBundleManager()

    private var parsedAmountCents: Int? {
        AmountParser.cents(from: amountText)
    }

    private var hasUnsavedChanges: Bool {
        guard let parsedAmountCents else { return false }
        return parsedAmountCents != invoice.amountCents
    }

    private var canSave: Bool {
        hasUnsavedChanges && parsedAmountCents != nil
    }

    private var showsValidationError: Bool {
        hasEdited && !amountText.isEmpty && parsedAmountCents == nil
    }

    var body: some View {
        Section("Betrag") {
            HStack {
                Text("Rechnungsbetrag")
                Spacer()
                TextField("0,00", text: $amountText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 120)
                    .onChange(of: amountText) { _, _ in
                        hasEdited = true
                        didSaveSuccessfully = false
                    }
                Text("€")
                    .foregroundStyle(.secondary)
            }

            if showsValidationError {
                Text("Ungültiger Betrag. Beispiele: 87,60 · 1234,56 · 87.60")
                    .font(.caption)
                    .foregroundStyle(.red)
            } else if hasUnsavedChanges, let parsedAmountCents {
                Text("Neuer Betrag: \(CurrencyFormatter.string(fromCents: parsedAmountCents)) — bitte speichern")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if didSaveSuccessfully {
                Text("Betrag gespeichert")
                    .font(.caption)
                    .foregroundStyle(.green)
            }

            Button("Betrag speichern") {
                saveAmount()
            }
            .disabled(!canSave)

            if invoice.status == .pending {
                Text("Korrekturen wirken sich auf ausstehende Upload-Pakete aus.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if invoice.uploadBundle != nil {
                Text("Das zugehörige Upload-Paket wird automatisch neu berechnet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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

    func loadAmountFromInvoice() {
        amountText = AmountParser.editableString(fromCents: invoice.amountCents)
        hasEdited = false
        didSaveSuccessfully = false
    }

    func saveIfNeeded() {
        guard canSave else { return }
        saveAmount()
    }

    private func saveAmount() {
        guard let parsedAmountCents else {
            errorMessage = "Bitte einen gültigen Betrag eingeben."
            return
        }

        do {
            try bundleManager.updateInvoiceAmount(
                invoice,
                amountCents: parsedAmountCents,
                in: modelContext
            )
            amountText = AmountParser.editableString(fromCents: invoice.amountCents)
            hasEdited = false
            didSaveSuccessfully = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
