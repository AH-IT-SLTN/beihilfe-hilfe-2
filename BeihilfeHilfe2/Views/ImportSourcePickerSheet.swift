import SwiftUI

struct ImportSourcePickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let includesFolder: Bool
    /// Size class of the presenting screen; regular width (iPad) gets a sheet fitted to its content.
    let presenterSizeClass: UserInterfaceSizeClass?
    let onSelect: (ImportSource) -> Void

    /// Natural height of the button stack, used as the ideal height of the fitted iPad sheet.
    @State private var contentHeight: CGFloat = 0

    /// Approximate height of the inline navigation bar above the content.
    private let navigationBarAllowance: CGFloat = 72

    private var usesFittedSheet: Bool { presenterSizeClass == .regular }

    init(
        includesFolder: Bool = false,
        presenterSizeClass: UserInterfaceSizeClass? = nil,
        onSelect: @escaping (ImportSource) -> Void
    ) {
        self.includesFolder = includesFolder
        self.presenterSizeClass = presenterSizeClass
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
            }
            .padding()
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                contentHeight = height
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .navigationTitle("Rechnung importieren")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Schließen") { dismiss() }
                }
            }
        }
        // A NavigationStack reports no content height of its own, so give the fitted sheet one.
        .frame(idealHeight: usesFittedSheet && contentHeight > 0 ? contentHeight + navigationBarAllowance : nil)
        .importSheetSizing(fitted: usesFittedSheet)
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

private extension View {
    /// iPhone: half-height sheet with detents. iPad: centered form sheet fitted to its content
    /// (detents would turn it into a bottom sheet with empty space below the buttons).
    @ViewBuilder
    func importSheetSizing(fitted: Bool) -> some View {
        if fitted, #available(iOS 18.0, *) {
            presentationSizing(.form.fitted(horizontal: false, vertical: true))
        } else {
            presentationDetents([.medium, .large])
        }
    }
}
