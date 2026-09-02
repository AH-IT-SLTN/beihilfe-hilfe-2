import SwiftUI

struct ImportSourcePickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let includesFolder: Bool
    let onSelect: (ImportSource) -> Void

    init(includesFolder: Bool = false, onSelect: @escaping (ImportSource) -> Void) {
        self.includesFolder = includesFolder
        self.onSelect = onSelect
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("Wähle, wie du die Rechnung hinzufügen möchtest.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 8)

                importButton(.camera, title: "Kamera", subtitle: "Rechnung fotografieren")
                importButton(.photos, title: "Fotos", subtitle: "Aus Mediathek wählen")
                importButton(.files, title: "Dateien", subtitle: "PDF oder Bild aus Dateien-App")

                if includesFolder {
                    importButton(.folder, title: "Ordner", subtitle: "Alle Rechnungen aus einem Ordner")
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Rechnung importieren")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Schließen") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .tint(AppTheme.primaryAction)
    }

    private func importButton(_ source: ImportSource, title: String, subtitle: String) -> some View {
        Button {
            dismiss()
            onSelect(source)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: source.systemImage)
                    .font(.title2)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
            }
            .padding(.horizontal, 16)
        }
        .primaryActionButton()
    }
}
