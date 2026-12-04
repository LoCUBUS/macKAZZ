# macKAZZ

Carlos und Floki bringen als kleine Pixelkatzen Leben auf den macOS-Desktop.
Die native App läuft in der Menüleiste und lässt die beiden laufen, schlafen,
miteinander spielen und den Mauszeiger jagen.

## Das sind Carlos und Floki

| Carlos | Floki |
| :---: | :---: |
| ![Pixelkatze Carlos, grau getigert](sampleKAZZ/file.png) | ![Pixelkatze Floki mit schwarzem Fell](sampleKAZZ/file-2.png) |
| Der grau getigerte Carlos | Der schwarze Floki |

Die Abbildungen zeigen die Figurenentwürfe, keine App-Screenshots.

## Voraussetzungen und Start

- macOS 27 oder neuer
- Xcode mit Swift-Toolchain

Im Projektordner die App bauen:

```sh
bash scripts/build-app.sh
```

Das Skript erstellt und signiert lokal `.build/macKAZZ.app`. Es handelt sich um
einen nicht notarisierten Entwicklungsbuild. Zum Starten im Finder **⌘⇧G**
drücken, den Pfad zum Projektordner mit `/.build/` am Ende eingeben und
**macKAZZ.app** öffnen. Das Pfotensymbol in der Menüleiste öffnet die Bedienung;
darüber lässt sich die App auch beenden.

## Bedienung

- **Pause / Fortsetzen:** Bewegungen und Animationen anhalten oder fortsetzen.
- **Aktivität:** Fünf Stufen von ruhig bis hyperaktiv; beim ersten Start ist
  Stufe 3 eingestellt. Die Stufe beeinflusst Geschwindigkeit und Verhalten.
- **Mit Mauszeiger spielen:** Die Mausjagd direkt starten. Auch selbstständig
  verfolgen die Katzen gelegentlich den Zeiger.
- **Anklicken und ziehen:** Eine Katze mit der Maus aufnehmen und absetzen.
  Transparente Bereiche lassen Klicks zur darunterliegenden App durch.
- **Fenster als Landeplätze:** Optional aktivieren und eine Katze nahe einer
  Fensteroberkante absetzen. Verschwindet das Fenster, etwa im Vollbildmodus,
  kehrt die Katze zum Bildschirmrand zurück.
- **Beim Anmelden starten:** Optional; standardmäßig ausgeschaltet. macOS kann
  eine Bestätigung in den Systemeinstellungen verlangen.

Die beiden können zwischen waagerecht angrenzenden Bildschirmen wechseln.
Auf dem Desktop erscheinen auch eigene kleine Spielzeug- und Schlafeffekte.

## Tests

```sh
swift test
```

Die automatisierten Tests prüfen die Verhaltenslogik, darunter Bewegung,
Aktivitätsstufen, Mausjagd und Bildschirmgeometrie. Sie ersetzen keine
Oberflächentests.

Manuell wurden unter anderem Pause, Ziehen, transparente Klickbereiche,
Fenster-Landeplätze, Mausjagd, Anmeldestart, Vollbild und ein Wechsel zwischen
zwei Monitoren geprüft. Das Entfernen eines Displays und unterschiedliche
Skalierungen sind noch nicht praktisch geprüft. Der automatische Monitorwechsel
ist derzeit nur für waagerecht angrenzende Bildschirme vorgesehen; das Verhalten
kann je nach macOS-Konfiguration und Spaces variieren.

## Datenschutz

Katzen und Spielzeuge sind nur grafische Darstellungen. macKAZZ verändert keine
Desktop-Dateien oder Icons und steuert weder Maus noch andere Apps. Für
Fenster-Landeplätze verwendet die App Fenstergeometrie, keine Fensterinhalte.
Die Vorlagenfotos bleiben lokal und werden zur Laufzeit nicht benötigt.
