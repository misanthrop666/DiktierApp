# DiktierApp

Lokale Diktat-App für macOS. Kein Abo, keine Cloud, keine Datenweitergabe — alles läuft auf deinem Rechner.

## Features

- **Globaler Hotkey** — Aufnahme starten/stoppen mit ⌘⌥K (frei konfigurierbar)
- **Lokale KI-Transkription** — Apple MLX Whisper läuft direkt auf dem Neural Engine
- **Streaming-Vorschau** — Text erscheint schon während der Aufnahme im Popover
- **Füllwörter-Filter** — entfernt automatisch „ähm", „also", „irgendwie" u.a.
- **Stille-Erkennung** — Aufnahme stoppt automatisch nach konfigurierbarer Pause
- **Menüleisten-App** — kein Dock-Icon, immer im Hintergrund bereit
- **Beim Start öffnen** — optional als Login-Item registrieren

## Voraussetzungen

| Voraussetzung | Version |
|---|---|
| macOS | 13 Ventura oder neuer |
| Mac mit Apple Silicon | M1 / M2 / M3 / M4 |
| Xcode Command Line Tools | beliebig |
| Python 3 + mlx-whisper | siehe unten |

## Installation

### 1. Xcode Command Line Tools

```bash
xcode-select --install
```

### 2. mlx-whisper installieren

```bash
pip install mlx-whisper
```

Das Modell (`whisper-large-v3-turbo`) wird beim ersten Start automatisch heruntergeladen (~800 MB).

### 3. App bauen und installieren

```bash
git clone https://github.com/empathie404-a11y/DiktierApp.git
cd DiktierApp
bash build.sh
```

Das Skript:
- kompiliert die App mit Swift Package Manager
- signiert mit dem ersten verfügbaren Apple-Development-Zertifikat (stabile TCC-Berechtigungen)
- installiert nach `/Applications/DiktierApp.app`

### 4. App starten

```bash
open /Applications/DiktierApp.app
```

Beim ersten Start erscheint ein **oranger Banner** in der Menüleiste → klicken → DiktierApp in **Systemeinstellungen → Datenschutz → Eingabehilfen** aktivieren. Das ist einmalig nötig damit der globale Hotkey funktioniert.

## Benutzung

| Aktion | Shortcut |
|---|---|
| Aufnahme starten | ⌘⌥K |
| Aufnahme stoppen | ⌘⌥K (nochmal) |
| Einstellungen öffnen | Popover → „Einstellungen" |

Der transkribierte Text wird automatisch in die Zwischenablage kopiert und direkt an der aktuellen Cursorposition eingefügt.

Während der Aufnahme zeigt das Popover nach ca. 4 Sekunden eine kursive Vorschau des bisher Erkannten.

## Einstellungen

- **Hotkey** — beliebige Modifier-Kombination + Taste; empfohlen: ⌘⌥ + Buchstabe der nirgends belegt ist
- **Auto-Stop** — Stille-Erkennung: 1 s / 2,5 s / 5 s / Nie
- **Füllwörter** — an/aus; gefilterte Wörter stehen in `FillWordFilter.swift`
- **Beim Start öffnen** — registriert die App via `SMAppService` als Login-Item

## Modell wechseln

In `WhisperTranscriber.swift` die Konstante `model` anpassen:

```swift
private let model = "mlx-community/whisper-large-v3-turbo"
```

Verfügbare Modelle: https://huggingface.co/mlx-community

## Signierung & TCC

`build.sh` wählt automatisch die beste verfügbare Signing-Identity:

1. **Apple Development** (empfohlen) — stabile Team-ID, TCC-Berechtigungen bleiben über Rebuilds erhalten
2. **Ad-hoc** — Fallback; TCC-Einträge werden bei jedem Build zurückgesetzt

Mit einem Apple-Development-Zertifikat (kostenlos mit Apple-ID + Xcode) muss Eingabehilfen und Mikrofon nur einmal genehmigt werden.

## Projektstruktur

```
DiktierApp/
├── Sources/DiktierApp/
│   ├── DiktierApp.swift          # @main, SwiftUI App + Settings-Scene
│   ├── AppDelegate.swift         # Lifecycle, Combine-Bindings
│   ├── AppState.swift            # Gemeinsamer State (@MainActor ObservableObject)
│   ├── AudioRecorder.swift       # AVAudioRecorder, Stille-Erkennung, Snapshots
│   ├── DictationCoordinator.swift# Hotkey → Aufnahme → Transkription
│   ├── HotkeyManager.swift       # CGEventTap (globaler Hotkey, Event-Unterdrückung)
│   ├── WhisperTranscriber.swift  # mlx_whisper Subprocess
│   ├── TextInserter.swift        # AX-basiertes Einfügen in aktive App
│   ├── FillWordFilter.swift      # Füllwörter entfernen
│   ├── StatusBarController.swift # NSStatusItem, Puls-Animation
│   ├── PopoverContentView.swift  # SwiftUI Popover-UI
│   └── SettingsView.swift        # Einstellungen (TabView)
├── Package.swift
├── Info.plist
├── DiktierApp.entitlements
├── make_icon.swift               # Generiert DiktierApp.icns
└── build.sh                      # Build, Sign, Install
```

## Lizenz

MIT
