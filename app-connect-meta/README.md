# App Store Connect metadata: Beihilfe Hilfe 2.0 (iOS 1.0)

Copy-paste source for App Store Connect → **BeihilfeHilfe2 → Vertrieb → iOS-App Version 1.0**.
Primary language: **Deutsch (de-DE)**.

## Current project parameters (from `project.pbxproj` / `Info.plist`)

| Parameter | Value | Note |
|---|---|---|
| Bundle ID | `de.beihilfehilfe2.app` | Must match the bundle ID of the App Store Connect app record |
| Product name | `BeihilfeHilfe2` | |
| Display name (home screen) | `Beihilfe Hilfe 2.0` | `Info.plist` → `CFBundleDisplayName` |
| Marketing version | `1.0` | `MARKETING_VERSION`, read by `Info.plist` via `$(MARKETING_VERSION)`. Matches App Store Connect |
| Build number | `10` | `CURRENT_PROJECT_VERSION`, read via `$(CURRENT_PROJECT_VERSION)`. Increase for every upload |
| Team | `5WTMYZ3FY7`, Automatic signing | |
| Deployment target | iOS 17.0 | |
| Devices | iPhone + iPad (`1,2`) | iPad screenshots are required |
| Development region | `de` | |
| Swift | 5.0 | |
| Info.plist | Manual (`GENERATE_INFOPLIST_FILE = NO`) | `INFOPLIST_KEY_*` build settings are ignored |
| Permissions | Camera, Photo Library | Both have German usage strings |
| File sharing | `UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`, `UISupportsDocumentBrowser` | |
| Encryption declaration | `ITSAppUsesNonExemptEncryption = NO` | No export-compliance question on upload |
| Privacy manifest | none | No required-reason APIs (UserDefaults, file timestamps…) found in code |
| App icon | 1024×1024, RGB, no alpha, full-bleed square | iOS applies the corner mask |

### Resolved issues (3 Dec 2026)

1. ~~Version mismatch 1.0.0 vs 1.0~~: `Info.plist` now uses `$(MARKETING_VERSION)` / `$(CURRENT_PROJECT_VERSION)`; version `1.0`, build `10`.
2. ~~Export compliance~~: `ITSAppUsesNonExemptEncryption = NO` added.
3. ~~Baked-in rounded icon corners~~: the icon is now a full-bleed square. Only the white corner pixels were changed.
4. ~~Misleading hero image~~: `Marketing/AppStore/hero-16x9.png` is marked as not for App Store use in `Marketing/README.md`.
5. ~~Missing URLs~~: privacy policy = [`DATENSCHUTZ.md`](../DATENSCHUTZ.md) on GitHub, support = GitHub Issues.

## Field-by-field: Produktseiteninformationen

| Field (ASC) | Limit | File | Chars |
|---|---|---|---|
| Name | 30 | `de-DE/name.txt` | 18 |
| Untertitel | 30 | `de-DE/subtitle.txt` | 27 |
| Werbetext | 170 | `de-DE/promotional_text.txt` | 168 |
| Beschreibung | 4000 | `de-DE/description.txt` | ~1,900 |
| Keywords | 100 | `de-DE/keywords.txt` | 96 |
| Support-URL | | `de-DE/support_url.txt` | |
| Marketing-URL | | `de-DE/marketing_url.txt` | |
| Datenschutzrichtlinien-URL (App-Informationen / App-Datenschutz) | | `de-DE/privacy_policy_url.txt` | |
| Copyright | | `de-DE/copyright.txt` | |
| Neue Funktionen | 4000 | `de-DE/release_notes_for_v1.1.txt` | not shown for the first version |

### Kopfzeile und Suchergebnisse (new header / search assets, iOS 27+)

Upload from `artwork/`. All PNGs are without alpha, as Apple requires:

| Placement | File | Size | Safe area |
|---|---|---|---|
| Kopfzeile (21:9) | `artwork/header-21x9-3840x1646.png` | 3840×1646 | 1646×661 @ (1097, 493) |
| Suchergebnisse (3:2) | `artwork/search-results-3x2-3840x2560.png` | 3840×2560 | 2168×1030 @ (836, 765) |
| Universal (16:9, both) | `artwork/universal-16x9-5244x2950.png` | 5244×2950 | 1402×962 @ (1921, 660) |

Use either the Universal asset alone (check "Use header asset in search results"), or upload the 21:9 and 3:2 files separately.
`artwork/_safe-area-previews/` contains the same images with the safe area outlined in red. Use those only for checking, never upload them.
Use "Vorschau" in App Store Connect to check the crop on each device.

The artwork has no text on purpose. App Store overlays name, icon and button, and text-free art needs no localization.
To regenerate: `swift app-connect-meta/tools/render_artwork.swift app-connect-meta/artwork --guides`

### App-Vorschauen und Bildschirmfotos

Simulators have been created for the required sizes (iOS 27.2 runtime):
- `Screenshots iPhone 6.9` (iPhone 17 Pro Max, 1320×2868)
- `Screenshots iPad 13` (iPad Pro 13-inch M5, 2064×2752)

Captured from the real app (German locale, status bar 9:41), using the fictitious invoices in
`screenshots/sample-invoices/` (regenerate with `swift app-connect-meta/tools/render_sample_invoices.swift <dir>`),
imported via the Photos picker with on-device OCR:

| # | Screen | iPhone 6.9" (1320×2868) | iPad 13" (2064×2752) |
|---|---|---|---|
| 1 | Übersicht – progress to 250 € + ready bundle | `screenshots/iphone-6.9/01-uebersicht.png` | `screenshots/ipad-13/01-uebersicht.png` |
| 2 | Import chooser (Kamera/Fotos/Dateien/Ordner) | `…/02-import.png` | `…/02-import.png` |
| 3 | Rechnungen list | `…/03-rechnungen.png` | `…/03-rechnungen.png` |
| 4 | Invoice detail with OCR result | `…/04-rechnung-detail.png` | `…/04-rechnung-detail.png` |
| 5 | Upload-Paket with transaction ID | `…/05-upload-paket.png` | `…/05-upload-paket.png` |
| 6 | Share sheet to the Beihilfe app | `…/06-teilen.png` | `…/06-teilen.png` |
| 7 | Archiv | `…/07-archiv.png` | `…/07-archiv.png` |

Upload them in this order.

**iPhone 6.1″/6.3″ slot** (App Store Connect asks for 1179×2556 or 1206×2622):
use `screenshots/iphone-6.3/` (1206×2622). These are the 6.9″ captures scaled down; the aspect ratios match within 0.1 %.

All screenshots are opaque PNGs without an alpha channel (required by App Store Connect).
To flatten new simulator captures, redraw them onto an opaque context (see `/tmp`-style helper in the commit history) or export as JPEG.

## App-Informationen

| Field | Recommendation |
|---|---|
| Primäre Kategorie | Finanzen |
| Sekundäre Kategorie | Produktivität |
| Inhaltsrechte | No third-party content |
| Altersfreigabe | Answer "No"/"None" to every question → 4+ |

## App-Datenschutz (privacy nutrition label)

**"Daten werden nicht erfasst"** (Data Not Collected). Everything is stored locally in SwiftData, with no analytics, no network and no third-party SDKs.
If you later add crash reporting or iCloud sync, update this.

## App-Prüfung

- Anmeldung erforderlich: **No**
- Notes: `review/review_notes.txt`
- Contact: your name, phone and email

Sources: [Apple – Creative assets specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications/)
