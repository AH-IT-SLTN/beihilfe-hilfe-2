# App Store Marketing Assets

Minimalist pastel artwork for **Beihilfe Hilfe 2.0**.

## Brand palette

| Color | Hex | Usage |
|-------|-----|-------|
| Mint | `#B8E8D8` | Primary background, accent |
| Lavender | `#D4C5F9` | Gradient, secondary |
| Peach / Coral | `#F4A896` | Heart, highlights |
| Sky | `#C5E4F9` | Optional accent |
| Text | `#3D3D3D` | Headlines on marketing art |

## Files

| File | Size | Purpose |
|------|------|---------|
| `../Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` | 1024×1024 | **App Store icon** (required) |
| `logo-mark.png` | 1:1 | Standalone logo mark (splash, docs) |
| `AppStore/hero-16x9.png` | 16:9 | Website / social only, **not for App Store** (see note below) |
| `AppStore/screenshot-frame-9x16.png` | 9:16 | Screenshot marketing frame template |

> **Note:** `hero-16x9.png` shows the line "Alle Dokumente werden verschlüsselt übertragen", which is not accurate: the app transmits nothing itself. Don't use it in App Store metadata (Guideline 2.3.1). App Store header and search artwork lives in `/app-connect-meta/artwork/`.

## App Store Connect checklist

### Required
- [x] App Icon 1024×1024 PNG (no transparency, no rounded corners)
- [ ] Screenshots per device size (see `/app-connect-meta/README.md`) (capture from simulator/device, optionally composite into `screenshot-frame-9x16.png`)

### Recommended screenshot sizes (iPhone)
- 6.7" — 1290 × 2796 px (iPhone 15 Pro Max)
- 6.5" — 1284 × 2778 px
- 5.5" — 1242 × 2208 px (if supporting older sizes)

### iPad (if targeting iPad)
- 12.9" — 2048 × 2732 px

## Usage in Xcode

- App icon is wired in `AppIcon.appiconset`
- Logo mark available as `Image("LogoMark")` in SwiftUI
- Accent color updated to pastel mint (`#B8E8D8`)

## Tips

1. Apple applies the rounded-rectangle mask — keep the icon full-bleed square
2. For German App Store listing, use the hero copy: *Rechnungen sammeln. Lokal erkennen. Sicher hochladen.*
3. Replace the template phone UI in marketing frames with real app screenshots from Xcode
