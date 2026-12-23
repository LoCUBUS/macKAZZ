# macKAZZ

Carlos und Floki bringen als kleine Pixelkatzen Leben auf den macOS-Desktop.
Die native App läuft in der Menüleiste und lässt die beiden laufen, schlafen,
miteinander spielen und den Mauszeiger jagen.

## Das sind Carlos und Floki

Carlos ist grau getigert, Floki hat schwarzes Fell. Die lokalen Bildvorlagen
werden nicht im Repository veröffentlicht.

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
  Stufe 3 eingestellt. Die Stufe beeinflusst die Auswahl und Dauer der
  Verhaltensweisen. Gehen und Rennen bewegen sich passend zu den Sprites mit
  80 beziehungsweise rund 333 Punkten pro Sekunde.
- **Mit Mauszeiger spielen:** Die Mausjagd direkt starten. Auch selbstständig
  verfolgen die Katzen gelegentlich den Zeiger. Sie folgen seiner horizontalen
  Position auf ihrer Laufbahn und wechseln am Ziel in die Standpose.
- **Anklicken und ziehen:** Eine Katze mit der Maus aufnehmen und absetzen.
  Transparente Bereiche lassen Klicks zur darunterliegenden App durch.
- **Fenster als Landeplätze:** Optional aktivieren und eine Katze nahe einer
  Fensteroberkante absetzen. Verschwindet das Fenster, etwa im Vollbildmodus,
  kehrt die Katze zum Bildschirmrand zurück.
- **Beim Anmelden starten:** Optional; standardmäßig ausgeschaltet. macOS kann
  eine Bestätigung in den Systemeinstellungen verlangen.

Die beiden können zwischen waagerecht angrenzenden Bildschirmen wechseln.
Sie sitzen, stehen, liegen, schlafen, blinzeln und strecken sich. Gelegentlich
rennen, springen oder spielen sie. Für Putzen und Getragenwerden gibt es noch
keine eigenen Animationsgrafiken; dafür erscheinen Sitz- oder Standposen.
Ein separat bewegtes Spielzeug ist noch nicht integriert.

## Tests

```sh
swift test
```

Die automatisierten Tests prüfen die Verhaltenslogik, darunter Bewegung,
Aktivitätsstufen, Mausjagd und Bildschirmgeometrie, sowie das Laden und Timing
der Animationen. Lauf-Tests vergleichen jeden Animationsschritt mit der
Weltbewegung und prüfen Richtungswechsel an beiden Rändern sowie das Anhalten
bei erreichtem Mausziel.
Sie ersetzen keine Oberflächentests.

### KAZZ-Konzept

Die App verwendet die 352 exportierten 160 × 160 Einzelbilder und
Animationsdaten aus `vonGPT/KAZZ`, gebündelt als SwiftPM-Ressourcen für Carlos
und Floki. Links- und Rechtsansichten sind separat gezeichnet; sie werden nicht
gespiegelt, damit insbesondere Flokis Augenfarben und die Zeichnung korrekt
bleiben. Das Manifest steuert Frame-Zahl, Dauer, Schleifen und Schrittweite.
Der Sprite-Anker liegt bei (80, 148).

Walk legt 64 Punkte in 800 ms zurück, Run 160 Punkte in 480 ms. Springen
verwendet die Sprung- und Lande-Frames ohne zusätzliche horizontale Bewegung;
die Höhe ist bereits im Bild enthalten. Sitzen, Liegen, Blinzeln, Dösen,
Schlafen und Strecken verwenden die Übergänge und Zeitwerte des Konzepts.
Das separat gezeichnete Wollknäuel und die autonome Spielrunde sind noch nicht
in die App integriert.

In einem früheren Entwicklungsstand wurden unter anderem Pause, Ziehen,
transparente Klickbereiche, Fenster-Landeplätze, Mausjagd, Anmeldestart,
Vollbild und ein Wechsel zwischen zwei Monitoren manuell geprüft. Diese
Prüfungen ersetzen keinen Desktoptest mit den neuen Grafiken. Der automatische
Monitorwechsel ist nur für waagerecht angrenzende Bildschirme vorgesehen; das
Verhalten kann je nach macOS-Konfiguration und Spaces variieren.

## Datenschutz

Katzen und Spielzeuge sind nur grafische Darstellungen. macKAZZ verändert keine
Desktop-Dateien oder Icons und steuert weder Maus noch andere Apps. Für
Fenster-Landeplätze verwendet die App Fenstergeometrie, keine Fensterinhalte.
Die Vorlagenfotos bleiben lokal und werden zur Laufzeit nicht benötigt.
