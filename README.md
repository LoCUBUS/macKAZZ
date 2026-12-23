# macKAZZ

Carlos und Floki bringen als kleine Pixelkatzen Leben auf den macOS-Desktop.
Die native App läuft in der Menüleiste und lässt die beiden laufen, schlafen,
miteinander spielen und den Mauszeiger jagen.

## Das sind Carlos und Floki

Carlos ist grau getigert, Floki hat schwarzes Fell. Die lokalen Bildvorlagen
werden nicht im Repository veröffentlicht.

## Voraussetzungen und Start

- macOS 27 oder neuer
- Xcode mit Swift-Toolchain ab Swift 6.0

Eine bereits laufende Instanz über das Pfotensymbol beenden. Im Projektordner
die App bauen und starten:

```sh
bash scripts/build-app.sh
open .build/macKAZZ.app
```

Das Skript bereinigt zuerst die Swift-Buildprodukte und erstellt und signiert
`.build/macKAZZ.app` lokal mit einer Ad-hoc-Signatur. Der Entwicklungsbuild ist
nicht notarisiert. Alternativ lässt sich die App im Finder öffnen: **⌘⇧G**
drücken und den vollständigen Pfad zu `.build/macKAZZ.app` eingeben. Das
Pfotensymbol in der Menüleiste öffnet die Bedienung; darüber lässt sich die App
auch beenden.

## Bedienung

- **Pause / Fortsetzen:** Bewegungen und Animationen anhalten oder fortsetzen.
- **Aktivität:** Fünf Stufen von ruhig bis hyperaktiv; beim ersten Start ist
  Stufe 3 eingestellt. Die Einstellung wird gespeichert und beeinflusst die
  Auswahl und Dauer der Verhaltensweisen. Gehen und Rennen bewegen sich passend
  zu den Sprites mit 80 beziehungsweise rund 333 Punkten pro Sekunde.
- **Mit Mauszeiger spielen:** Beide Katzen verfolgen den Zeiger für höchstens
  acht Sekunden; auch selbstständig beginnen sie gelegentlich eine Mausjagd.
  Sie folgen seiner horizontalen Position auf ihrer jeweiligen Laufbahn und
  wechseln beim Erreichen des erreichbaren X-Ziels in die Standpose. Eine bereits
  beendete Mausjagd wird bei erneuter Mausbewegung nicht automatisch fortgesetzt.
- **Anklicken und ziehen:** Eine Katze mit der Maus aufnehmen und absetzen.
  Transparente Bildbereiche sollen Klicks zur darunterliegenden App durchlassen.
- **Fenster als Landeplätze:** Optional aktivieren und eine Katze nahe einer
  Fensteroberkante absetzen. Verschwindet das Fenster, etwa im Vollbildmodus,
  kehrt die Katze zum unteren Rand der sichtbaren Bildschirmfläche zurück. Die
  Einstellung wird gespeichert.
- **Beim Anmelden starten:** Optional über macOS verwaltet. macOS kann eine
  Bestätigung in den Systemeinstellungen verlangen.

Die beiden können zwischen waagerecht angrenzenden Bildschirmen wechseln; das
Verhalten hängt von der Bildschirmkonfiguration ab.
Sie sitzen, stehen, liegen, schlafen, blinzeln und strecken sich. Gelegentlich
rennen, springen oder spielen sie. Für Putzen und Getragenwerden gibt es noch
keine eigenen Animationsgrafiken; dafür erscheinen Sitz- oder Standposen.
Ein separat bewegtes Spielzeug und die autonome Spielrunde aus dem Konzept sind
noch nicht integriert.

## Tests

```sh
swift test
```

Die automatisierten Tests prüfen die Verhaltenslogik, darunter Bewegung,
Aktivitätsstufen, Mausjagd und Bildschirmgeometrie sowie das Laden und Timing
der Animationen. Ein Run-Test vergleicht acht Animationsschritte mit der
Weltbewegung; weitere Tests prüfen Richtungswechsel an beiden Rändern und das
Anhalten am horizontalen Mausziel.

Die Tests simulieren nicht den vollständigen App-Timer mit echten Fenstern und
Bildschirmen und ersetzen keinen Desktoptest. Für den zuletzt vorgenommenen
Mausjagd-Fix ist noch nicht praktisch bestätigt, ob das gemeldete Rennen auf
der Stelle insgesamt behoben ist.

## KAZZ-Konzept und Umsetzungsstand

Das exportierte Konzept und seine Vorschau liegen unter `vonGPT/KAZZ`;
`KAZZ-Handbuch.html` beschreibt die **Zielversion**, nicht ausschließlich die
bereits implementierten Funktionen. Die App lädt das Manifest und 352
exportierte 160 × 160 Einzelbilder aus `Sources/CatCore/Resources/KAZZ` als
SwiftPM-Ressourcen. Links- und Rechtsansichten sind separat gezeichnet und
werden nicht gespiegelt. Das Manifest liefert Frame-Zahlen, Frame-Dauern,
Schleifen und Schrittweiten; der Sprite-Anker liegt bei (80, 148).

Walk legt 64 Punkte in 800 ms zurück, Run 160 Punkte in 480 ms. Die Sprung- und
Lande-Frames enthalten die Höhe bereits im Bild; zusätzliche horizontale Bewegung
gibt es dabei nicht. Für Sitzen, Liegen und Schlafen sind Übergänge vorhanden;
Haltedauern und Auswahl der Verhaltensweisen werden von der App gesteuert und
entsprechen nicht vollständig den Empfehlungen des Handbuchs.

Auch die Mausjagd ist eine vereinfachte Umsetzung: Das Konzept sieht unter
anderem Abstands- und Richtungswechsel-Schwellen sowie eine Koordination beider
Katzen vor. Diese Regeln und ein separater Schalter zum Deaktivieren der
automatischen Verfolgung sind noch nicht implementiert.

In einem früheren Entwicklungsstand wurden unter anderem Pause, Ziehen,
transparente Klickbereiche, Fenster-Landeplätze, Mausjagd, Anmeldestart,
Vollbild und ein Wechsel zwischen zwei Monitoren manuell geprüft. Diese
Prüfungen ersetzen keinen Desktoptest mit den neuen Grafiken. Der automatische
Monitorwechsel ist nur für waagerecht angrenzende Bildschirme vorgesehen und
kann je nach macOS-Konfiguration und Spaces variieren.

## Datenschutz

Die Katzen sind nur grafische Darstellungen. macKAZZ verändert keine
Desktop-Dateien oder Icons und steuert weder Maus noch andere Apps. Für
Fenster-Landeplätze verwendet die App Fenstergeometrie, keine Fensterinhalte.
Die Vorlagenfotos bleiben lokal und werden zur Laufzeit nicht benötigt.
