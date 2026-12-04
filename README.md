# Beihilfe Hilfe 2.0

iOS app for collecting medical invoices (Beihilfe), running **local OCR**, and bundling documents into upload tasks when a configurable threshold (default **250 €**) is reached.

## Features

- **Local OCR** — On-device text recognition via Apple Vision (no cloud, no third-party OCR SDK)
- **Import from Files** — Pick individual PDFs/images or entire folders from the iOS Files app
- **Share extension** — Share photos or PDFs from any app (Photos, Mail, Files, Safari) directly to *Beihilfe Hilfe 2.0*; they are imported the next time the app opens
- **Inbox folder** — Alternatively save files via „In Dateien sichern“ to *Auf meinem iPhone → Beihilfe Hilfe 2.0 → Eingang*; they are imported the same way
- **Watched folder** — Select a folder to re-scan for new invoices
- **Threshold bundling** — Automatically creates an upload package when pending invoices reach the threshold (e.g. 250 €)
- **Transaction IDs** — Each upload bundle gets a unique ID: `BH2-YYYYMMDD-XXXXXXXX`
- **Share to portal apps** — Share all documents via the iOS share sheet (e.g. [eBeihilfe App HE](https://apps.apple.com/de/app/ebeihilfe-app-he/id1474343167))
- **Archive** — Mark a bundle as uploaded; it moves to the archive with all linked invoices

## Requirements

- Xcode 15+
- iOS 17+
- iPhone or iPad

## Getting started

1. Open **`BeihilfeHilfe2.xcodeproj`** in Xcode (double-click the `.xcodeproj` file — do not open the inner `project.xcworkspace` manually)
2. Set your **Development Team** under Signing & Capabilities
3. Build and run on a device or simulator (OCR works best on device with real scans)

## Workflow

```mermaid
flowchart LR
    A[Import PDF/Bild] --> B[Lokales OCR]
    B --> C[Betrag extrahieren]
    C --> D{Ausstehend >= Schwelle?}
    D -->|Ja| E[Upload-Paket + Transaktions-ID]
    D -->|Nein| F[Warten / weiter sammeln]
    E --> G[Teilen an eBeihilfe / Portal]
    G --> H[Als hochgeladen markieren]
    H --> I[Archiv]
```

1. Import invoices from **Übersicht** or **Rechnungen**
2. OCR extracts amount, provider, and date where possible
3. When the pending total reaches the threshold, an **Upload-Paket** is created
4. Open the bundle → **An eBeihilfe / Portal teilen** → pick the target app
5. After upload, tap **Hochgeladen & archivieren**

## Project structure

```
BeihilfeHilfe2/
├── Models/          # SwiftData models (Invoice, UploadBundle, Settings)
├── Services/        # OCR, import, bundling, archive, folder watcher
├── Utilities/       # Transaction ID, currency formatting
└── Views/           # SwiftUI tabs and detail screens
```

## Settings

- **Schwellenwert** — Upload threshold in EUR (default 250 €)
- **Automatisch Pakete erstellen** — Toggle auto-bundling when threshold is met
- **Ordner in Dateien-App wählen** — Bookmark a folder for periodic scans

## Branding

Minimalist pastel logo and App Store artwork live in `BeihilfeHilfe2/Marketing/`. The 1024×1024 app icon is configured in `Assets.xcassets/AppIcon.appiconset`. See `BeihilfeHilfe2/Marketing/README.md` for the full asset checklist.

## Notes

- OCR accuracy depends on scan quality; amounts can be corrected in the invoice detail view
- The eBeihilfe app has no public upload API; sharing uses the standard iOS share sheet
- All data stays on device (SwiftData + local file copies)

## Datenschutz

See [DATENSCHUTZ.md](DATENSCHUTZ.md). App Store metadata lives in [`app-connect-meta/`](app-connect-meta/README.md).

## License

See [LICENSE](LICENSE).
