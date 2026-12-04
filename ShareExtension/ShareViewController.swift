import UIKit
import UniformTypeIdentifiers

/// Receives photos and PDFs from the share sheet and drops them into the shared inbox of the
/// App Group. The app imports them (duplicate check, OCR, bundling) the next time it is opened;
/// the extension itself only copies files, because share extensions have very little memory.
final class ShareViewController: UIViewController {
    /// Must match `InboxService.appGroupIdentifier` in the app.
    nonisolated private static let appGroupIdentifier = "group.de.beihilfehilfe2.app"
    nonisolated private static let inboxFolderName = "Eingang"
    private static let supportedTypes: [UTType] = [.pdf, .image]

    private let card = UIView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let closeButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        buildInterface()
        Task { await receiveSharedItems() }
    }

    // MARK: Receiving

    private func receiveSharedItems() async {
        guard let inbox = Self.sharedInboxURL() else {
            showResult(success: false, title: "Nicht verfügbar", message: "Der gemeinsame Speicher der App ist nicht erreichbar.")
            return
        }

        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
            .flatMap { $0.attachments ?? [] }

        var saved = 0
        var skipped = 0
        for provider in providers {
            guard let type = Self.supportedTypes.lazy.compactMap({ supported in
                provider.registeredContentTypes.first { $0.conforms(to: supported) }
            }).first else {
                skipped += 1
                continue
            }

            if await save(provider, as: type, into: inbox) {
                saved += 1
            } else {
                skipped += 1
            }
        }

        if saved > 0 {
            var message = "Öffne Beihilfe Hilfe 2.0 – die Belege werden dann automatisch importiert und ausgewertet."
            if skipped > 0 {
                message += "\n\(skipped) Element(e) wurden übersprungen (nur Fotos und PDFs)."
            }
            showResult(success: true, title: "\(saved) Beleg(e) hinzugefügt", message: message)
            try? await Task.sleep(for: .seconds(2))
            close()
        } else {
            showResult(success: false, title: "Nichts hinzugefügt", message: "Es können nur Fotos und PDF-Dateien hinzugefügt werden.")
        }
    }

    /// Copies one shared item into its own folder in the inbox, keeping the original file name.
    private func save(_ provider: NSItemProvider, as type: UTType, into inbox: URL) async -> Bool {
        let itemFolder = inbox.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fallbackName = "Beleg-\(Self.timestamp()).\(type.preferredFilenameExtension ?? "jpg")"

        do {
            try FileManager.default.createDirectory(at: itemFolder, withIntermediateDirectories: true)

            // Prefer the file itself; it is only valid inside the callback, so copy it right there.
            let copied: Bool = await withCheckedContinuation { continuation in
                _ = provider.loadFileRepresentation(for: type, openInPlace: false) { url, _, _ in
                    guard let url else {
                        continuation.resume(returning: false)
                        return
                    }
                    let name = Self.fileName(url.lastPathComponent, type: type, fallback: fallbackName)
                    let destination = itemFolder.appendingPathComponent(name)
                    continuation.resume(returning: (try? FileManager.default.copyItem(at: url, to: destination)) != nil)
                }
            }
            if copied { return true }

            // Some apps only offer the raw data (e.g. edited screenshots).
            let data: Data? = await withCheckedContinuation { continuation in
                _ = provider.loadDataRepresentation(for: type) { data, _ in
                    continuation.resume(returning: data)
                }
            }
            guard let data else {
                try? FileManager.default.removeItem(at: itemFolder)
                return false
            }
            try data.write(to: itemFolder.appendingPathComponent(fallbackName))
            return true
        } catch {
            try? FileManager.default.removeItem(at: itemFolder)
            return false
        }
    }

    nonisolated private static func sharedInboxURL() -> URL? {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) else {
            return nil
        }
        let inbox = container.appendingPathComponent(inboxFolderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        return inbox
    }

    /// Keeps the shared name but makes sure it carries a file extension the app can import.
    nonisolated private static func fileName(_ name: String, type: UTType, fallback: String) -> String {
        guard !name.isEmpty else { return fallback }
        let ext = (name as NSString).pathExtension
        if !ext.isEmpty, UTType(filenameExtension: ext)?.conforms(to: type) == true {
            return name
        }
        return name + "." + (type.preferredFilenameExtension ?? "jpg")
    }

    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }

    // MARK: Interface

    private func buildInterface() {
        view.backgroundColor = UIColor.black.withAlphaComponent(0.25)

        card.backgroundColor = .systemBackground
        card.layer.cornerRadius = 20
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        iconView.image = UIImage(systemName: "doc.badge.plus")
        iconView.tintColor = .systemGreen
        iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 36, weight: .semibold)
        iconView.contentMode = .scaleAspectFit

        titleLabel.text = "Wird hinzugefügt …"
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        messageLabel.text = "Beihilfe Hilfe 2.0"
        messageLabel.font = .preferredFont(forTextStyle: .subheadline)
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        spinner.startAnimating()

        closeButton.setTitle("Schließen", for: .normal)
        closeButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        closeButton.addAction(UIAction { [weak self] _ in self?.close() }, for: .touchUpInside)
        closeButton.isHidden = true

        let stack = UIStackView(arrangedSubviews: [iconView, titleLabel, messageLabel, spinner, closeButton])
        stack.axis = .vertical
        stack.spacing = 12
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: view.layoutMarginsGuide.leadingAnchor),
            card.trailingAnchor.constraint(lessThanOrEqualTo: view.layoutMarginsGuide.trailingAnchor),
            card.widthAnchor.constraint(equalToConstant: 320).withPriority(.defaultHigh),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
        ])
    }

    private func showResult(success: Bool, title: String, message: String) {
        spinner.stopAnimating()
        spinner.isHidden = true
        iconView.image = UIImage(systemName: success ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
        iconView.tintColor = success ? .systemGreen : .systemOrange
        titleLabel.text = title
        messageLabel.text = message
        closeButton.isHidden = success
    }

    private func close() {
        extensionContext?.completeRequest(returningItems: nil)
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}
