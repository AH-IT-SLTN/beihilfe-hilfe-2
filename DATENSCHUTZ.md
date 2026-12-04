# Datenschutzerklärung – Beihilfe Hilfe 2.0

Stand: 4. Dezember 2026

Diese Datenschutzerklärung gilt für die iOS-App **Beihilfe Hilfe 2.0** (Bundle-ID `de.beihilfehilfe2.app`).

## Kurzfassung

**Die App überträgt keine Daten an den Entwickler.** Es gibt keine Server des Entwicklers, kein Tracking und keine Werbung.
Alle Rechnungen, erkannten Beträge und Einstellungen werden lokal auf deinem Gerät gespeichert und verarbeitet.

Nur wenn du die Funktion **„Direkt an eBeihilfe einreichen“** einschaltest und ein Paket aktiv einreichst, sendet die App deine Belege und Antragsangaben direkt an das eBeihilfe-Portal des Landes Hessen (`ebeihilfe.hessen.de`). Diese Funktion ist derzeit nur in Testversionen (TestFlight) verfügbar. Details unten.

## Verantwortlicher

Adam Hermann (AH IT-SLTN)
Kontakt: [GitHub Issues](https://github.com/AH-IT-SLTN/beihilfe-hilfe-2/issues)

## Welche Daten verarbeitet die App?

Die App verarbeitet nur Daten, die du selbst hinzufügst, und nur auf deinem Gerät:

| Daten | Zweck | Speicherort |
|---|---|---|
| Rechnungsdokumente (PDF, Bilder) | Sammeln und Weitergeben deiner Belege | Lokal im App-Container auf deinem Gerät |
| Per Texterkennung erkannte Angaben (Betrag, Praxis, Datum) | Summieren der offenen Rechnungen, Bilden von Upload-Paketen | Lokal auf deinem Gerät |
| Einstellungen (Schwellenwert, gewählter Ordner) | Funktion der App | Lokal auf deinem Gerät |
| eBeihilfe-Zugangsdaten (Dienstnummer, Passwort, PIN) – nur bei Direkt-Einreichung | Anmeldung bei eBeihilfe | Schlüsselbund (Keychain) deines Geräts, nur im entsperrten Zustand lesbar und nicht auf andere Geräte übertragbar |
| Antragsangaben (Antragsart, Rente, Versorgungsempfänger seit, Widerspruch Telearbeit) – nur bei Direkt-Einreichung | Ausfüllen des Kurz- bzw. Langantrags | Lokal auf deinem Gerät |

Die Texterkennung (OCR) erfolgt mit dem Apple-Framework *Vision* direkt auf dem Gerät. Es werden keine Dokumente zur Analyse an Server gesendet.

## Berechtigungen

- **Kamera:** nur zum Fotografieren von Rechnungen, wenn du diese Funktion auswählst.
- **Fotos:** nur zum Importieren von Rechnungsbildern, die du selbst auswählst.
- **Dateien / Ordner:** nur für Dokumente und Ordner, die du in der Dateien-App auswählst. Für einen überwachten Ordner speichert die App lokal eine Zugriffsberechtigung (Bookmark).

- **Teilen-Menü:** Wenn du Fotos oder PDFs über das Teilen-Menü an „Beihilfe Hilfe 2.0“ gibst, legt die App-Erweiterung sie nur lokal in einem gemeinsamen Speicherbereich von App und Erweiterung auf deinem Gerät ab. Beim nächsten Öffnen importiert die App sie und entfernt sie dort wieder. Dabei wird nichts übertragen.

Du kannst diese Berechtigungen jederzeit in den iOS-Einstellungen widerrufen.

## Kein Tracking

- Kein Benutzerkonto beim Entwickler
- Keine Server des Entwicklers, keine Cloud-Synchronisierung
- Keine Analyse- oder Tracking-Dienste, keine Werbung, keine SDKs von Drittanbietern

## Direkt-Einreichung an eBeihilfe (optional, Beta)

Diese Funktion ist standardmäßig ausgeschaltet und nur in Testversionen der App sichtbar. Sie überträgt Daten nur, wenn du sie in den Einstellungen einschaltest, deine Zugangsdaten hinterlegst und ein Paket mit „Jetzt verbindlich einreichen“ (bzw. dein Konto mit „Anmeldung prüfen“) bestätigst.

**Empfänger:** das eBeihilfe-Portal des Landes Hessen unter `https://ebeihilfe.hessen.de`, betrieben für die Beihilfestelle des Landes Hessen. Für die Verarbeitung dort gilt die Datenschutzerklärung von eBeihilfe Hessen. Die Daten gehen direkt von deinem Gerät an diesen Server, nicht über den Entwickler.

**Übertragene Daten:**

| Daten | Zweck |
|---|---|
| Dienstnummer und Passwort | Anmeldung an deinem eBeihilfe-Konto (verschlüsselte HTTPS-Verbindung) |
| Aus Passwort und PIN abgeleitete Prüfwerte (nicht die PIN selbst) | Bestätigung des Antrags gegenüber dem Server |
| Seiten deiner Rechnungen als Bilder | Einreichung der Belege; PDFs werden dazu auf dem Gerät in Bilder umgewandelt |
| Antragsangaben: Antragsart, Anzahl Belege, gerundeter Gesamtbetrag, Rente/Rentenmitteilung, Versorgungsempfänger seit, Widerspruch Telearbeit, Eingangsdatum | Ausfüllen des Antrags |
| Deine Stammdaten (Name, Geburtsdatum, Personalnummer, E-Mail) | werden aus deinem eBeihilfe-Konto geladen und unverändert in den Antrag übernommen |

Die Belegseiten und Antragsangaben werden vor dem Senden zusätzlich auf deinem Gerät mit deinem persönlichen eBeihilfe-Schlüssel verschlüsselt (Ende-zu-Ende-Verschlüsselung wie im eBeihilfe-Portal). Name, Geburtsdatum und E-Mail aus deinem Konto speichert die App nicht dauerhaft.

**Wichtig:** Beihilfe Hilfe 2.0 ist **keine offizielle App** des Landes Hessen oder der Beihilfestelle. Die App nutzt dieselbe Schnittstelle wie das eBeihilfe-Webportal. Ob ein Antrag eingegangen ist, prüfst du verbindlich im eBeihilfe-Portal oder in der offiziellen eBeihilfe-App.

Du kannst die Zugangsdaten jederzeit im eBeihilfe-Profil der App mit „Zugangsdaten löschen“ entfernen. Bitte tu das vor dem Löschen der App, denn iOS kann Einträge im Schlüsselbund auch nach dem Löschen einer App aufbewahren.

## Testversionen (TestFlight)

Wenn du die App über TestFlight testest, kann Apple Absturzberichte, Nutzungsdaten der Testversion und dein Feedback erheben und an den Entwickler weitergeben, sofern du dem in TestFlight zustimmst. Dafür gilt die [Datenschutzerklärung von Apple zu TestFlight](https://www.apple.com/legal/privacy/data/de/testflight/).

## Weitergabe durch dich

Wenn du ein Upload-Paket über das iOS-Teilen-Menü an eine andere App weitergibst (z. B. die App deiner Beihilfestelle), entscheidest du selbst über diese Übermittlung. Für die weitere Verarbeitung gilt die Datenschutzerklärung der jeweiligen Ziel-App bzw. des Anbieters.

## Gerätesicherung

Die Daten der App sind Teil deiner normalen Gerätesicherung (iCloud-Backup bzw. Backup über Mac/PC), sofern du diese aktiviert hast. Diese Sicherung wird von Apple bzw. von dir verwaltet, nicht vom Entwickler.
Über die Dateien-App („Auf meinem iPhone/iPad“ → „Beihilfe Hilfe 2.0“) kannst du die importierten Dokumente einsehen.

## Löschung

Wenn du die App löschst, werden alle ihre Daten (Datenbank und importierte Dokumente) von deinem Gerät entfernt. Gespeicherte Zugangsdaten löschst du vorher im eBeihilfe-Profil (siehe oben). Bereits an eBeihilfe eingereichte Anträge bleiben dort gespeichert; dafür ist die Beihilfestelle verantwortlich.

## Deine Rechte

Da der Entwickler keine personenbezogenen Daten von dir erhält (abgesehen von freiwilligem TestFlight-Feedback), liegen ihm keine Daten vor, über die Auskunft erteilt oder die berichtigt oder gelöscht werden könnten. Unabhängig davon hast du nach der DSGVO das Recht, dich bei einer Datenschutz-Aufsichtsbehörde zu beschweren.

## Hinweis zu dieser Seite

Diese Datenschutzerklärung wird auf GitHub veröffentlicht. Beim Aufruf dieser Seite gilt die [Datenschutzerklärung von GitHub](https://docs.github.com/de/site-policy/privacy-policies/github-general-privacy-statement).

## Änderungen

Sollte eine künftige Version der App zusätzliche Daten verarbeiten, wird diese Datenschutzerklärung vorher aktualisiert.
