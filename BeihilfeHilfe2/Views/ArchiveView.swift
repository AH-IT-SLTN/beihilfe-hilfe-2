import SwiftUI
import SwiftData

struct ArchiveView: View {
    @Query(
        filter: #Predicate<UploadBundle> { $0.statusRaw == "archived" },
        sort: \UploadBundle.archivedAt,
        order: .reverse
    )
    private var archivedBundles: [UploadBundle]

    var body: some View {
        NavigationStack {
            Group {
                if archivedBundles.isEmpty {
                    ContentUnavailableView(
                        "Archiv ist leer",
                        systemImage: "archivebox",
                        description: Text("Hochgeladene und abgeschlossene Pakete erscheinen hier.")
                    )
                } else {
                    List(archivedBundles) { bundle in
                        NavigationLink {
                            UploadBundleDetailView(bundle: bundle)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(bundle.transactionID)
                                    .font(.subheadline.monospaced())
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                Text("\(bundle.invoices.count) Dokument(e) · \(CurrencyFormatter.string(from: bundle.totalAmount))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if let archivedAt = bundle.archivedAt {
                                    Text("Archiviert: \(archivedAt.formatted(date: .abbreviated, time: .shortened))")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }
            }
            .readableContentWidth()
            .navigationTitle("Archiv")
        }
    }
}
