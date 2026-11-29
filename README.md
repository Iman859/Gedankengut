# Gedankengut

> Ein persönliches Journal, das rohe Gedanken in ein lesbares Buch verwandelt.

Gedankengut ist eine Journal-App für Android (und später macOS). Ziel ist es,
das Schreiben so einfach und angenehm zu machen, dass es zur Gewohnheit wird –
egal ob abends vor dem Schlafengehen oder spontan zwischendurch.

Schnell hingetippte, ungeordnete Gedanken werden ästhetisch formatiert,
korrigiert und in **Kapitel** sortiert, sodass mit der Zeit ein Buch über das
eigene Leben entsteht.

## Warum?

Schreiben ist eine der wirksamsten Methoden, um innere Ruhe zu finden, Gefühle
zu verstehen und bessere Entscheidungen zu treffen. Die App stützt sich auf
Erkenntnisse aus der Psychologie, unter anderem:

- **Expressives Schreiben** (Pennebaker) – über Gefühle schreiben und dabei Sinn finden
- **Gefühle benennen** (Affect Labeling, Lieberman) – präzise Worte für Emotionen beruhigen
- **Selbstdistanzierung** (Kross) – die eigene Situation aus Abstand betrachten
- **Narrative Identität** (McAdams) – das eigene Leben als Geschichte mit Kapiteln verstehen

## Geplante Funktionen

- [x] Schnelles, ablenkungsfreies Schreiben – komplett offline, Daten bleiben auf dem Gerät
- [x] Automatisches Speichern und Übersicht aller Einträge
- [x] Buch-Design mit Kapiteln (dunkelblau, lila, ruhig, im Stil eines Notizbuchs)
- [x] Buch-Fassung mit KI: korrigiert, geordnet, mit Titel und Kapitel (das Original bleibt immer erhalten)
- [x] Inhaltsverzeichnis, Seiten selbst einordnen, Kapitel umbenennen, zusammenlegen und löschen
- [ ] Schreibmodi: freies Schreiben, Gefühle benennen, Gedanken-Check, Entscheidungen
- [ ] Wochenrückblick und Export als Buch (PDF)
- [ ] macOS-Version

## Status

✅ **Phase 1 – Kern abgeschlossen.** Die App startet direkt auf einer leeren
Seite, speichert automatisch in einer lokalen Datenbank und zeigt alle
Einträge in einer Übersicht (öffnen, weiterschreiben, löschen).

✅ **Phase 2 – Design „Neon-Eleganz“ abgeschlossen.** Nachtblaues Design mit
Neon-Akzenten und Sternenhimmel, Schreibseite mit Fokus-Leuchten, Übersicht als
Zeitstrahl, Buchansicht mit Kapiteln und 3D-Umblättern, eigenes App-Icon.

✅ **Phase 4 – KI-Unterstützung abgeschlossen.** Aus jedem rohen Eintrag
entsteht im Hintergrund eine korrigierte, geordnete Buch-Fassung mit Titel und
Kapitel. Die Kapitel sind breite Lebensbereiche (etwa „Studium“ oder
„Familie“). Im Buch lässt sich jederzeit zur Rohfassung umschalten. Über ein
Inhaltsverzeichnis springt man direkt zu jeder Seite. Titel und Kapitel lassen
sich selbst ändern, Kapitel umbenennen, zusammenlegen und löschen.

🚧 **Als Nächstes: Phase 3 – Reflexion** – Schreibmodi wie „Gefühle benennen“
oder „Gedanken-Check“.

## Technik

- [Flutter](https://flutter.dev) (Programmiersprache Dart) – eine Codebasis für Android und macOS
- Lokale Datenbank: SQLite über [Drift](https://drift.simonbinder.eu)
- Buch-Helfer: kleines Python-Programm (nur Standardbibliothek), das
  [Claude Code](https://docs.anthropic.com/en/docs/claude-code/overview) aufruft
- Server: Linux-VM mit [Tailscale Funnel](https://tailscale.com/docs/features/tailscale-funnel)
  für HTTPS, Kosten-Not-Aus als Cloud Run function
- Der gesamte Code ist ausführlich auf Deutsch kommentiert

## Buch-Fassung mit KI

```
 App ──HTTPS──▶ Buch-Helfer (eigener Server) ──▶ Claude (Anthropic)
```

- **Wann:** Die App schickt einen Eintrag, sobald du die Seite verlässt (neue
  Seite, Übersicht oder App in den Hintergrund), und beim Start alles, was noch
  fehlt oder veraltet ist. Immer einen Eintrag nach dem anderen, der älteste
  zuerst. Ohne Netz versucht sie es später erneut.
- **Was zurückkommt:** die Buch-Fassung, ein Titel, ein passendes Kapitel und
  manchmal ein kurzer Hinweis (z. B. was bewusst weggelassen wurde). Die
  Anweisungen an die KI stehen in [`helfer/prompt.txt`](helfer/prompt.txt).
- **Deine Wahl gilt:** Titel und Kapitel vergibt die KI nur bei der ersten
  Buch-Fassung. Was du danach selbst änderst, bleibt so.
- **Privatsphäre:** Die Rohfassung bleibt unverändert auf dem Gerät. Der Text
  geht nur an den eigenen Helfer und von dort an Claude. Der Helfer speichert
  nichts, sein Protokoll enthält nie Inhalte. Adresse und Schlüssel des Helfers
  liegen verschlüsselt auf dem Gerät (der Schlüssel dafür steckt im
  Android-Keystore) und sind von der Android-Sicherung ausgenommen.
- **Ohne Helfer** funktioniert die App wie bisher komplett offline, nur eben
  ohne Buch-Fassung.

Einrichten und betreiben:

- [`helfer/LIESMICH.md`](helfer/LIESMICH.md) – Helfer, Schnittstelle,
  Einrichtung auf dem Server (systemd, Tailscale Funnel)
- [`server/kosten-notaus/LIESMICH.md`](server/kosten-notaus/LIESMICH.md) –
  Kosten-Not-Aus: trennt die Abrechnung, sobald ein Budget überschritten ist
  (Google Cloud kennt keine harte Kostengrenze)

In der App trägst du Adresse und Schlüssel einmalig unter **Einträge → Zahnrad
(Buch-Helfer)** ein. „Speichern & testen“ prüft die Verbindung.

## Selbst bauen

Voraussetzungen: [Flutter](https://docs.flutter.dev/get-started/install) und das Android SDK.

```bash
# Abhängigkeiten herunterladen
flutter pub get

# App auf einem verbundenen Android-Gerät starten
flutter run

# Tests ausführen
flutter test

# Tests des Buch-Helfers und des Not-Aus (Python 3.11+, ohne echte KI-Aufrufe)
python3 -m unittest discover -s helfer
(cd server/kosten-notaus && python3 -m unittest test_notaus)
```

## App-Icon

Das Icon „Kopf voller Sterne“ liegt als bearbeitbare SVG-Quelle in
[`icon/quelle/`](icon/quelle/) – aufgeteilt in die Ebenen, die Android für ein
adaptives Icon braucht:

| Datei | Inhalt |
| --- | --- |
| `hintergrund.svg` | Nachthimmel-Verlauf |
| `vordergrund.svg` | Kopf mit Sternen und Leuchten |
| `monochrom.svg` | einfarbige Fassung für die „Designsymbole“ (Android 13+) |

Nach einer Änderung an den SVGs wird das Icon neu erzeugt mit:

```bash
# einmalig: Werkzeuge zum Umwandeln der SVGs installieren
brew install librsvg imagemagick

# SVG → PNG (icon/png/) → alle Android-Icon-Größen
bash icon/erzeugen.sh
```

Das Skript nutzt das Paket [`flutter_launcher_icons`](https://pub.dev/packages/flutter_launcher_icons);
dessen Einstellungen stehen in [`flutter_launcher_icons.yaml`](flutter_launcher_icons.yaml).

## Lizenz

[MIT](LICENSE) © 2026 Iman859
