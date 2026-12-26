# macKAZZ

Carlos, Floki und Cooky bringen als kleine Pixelkatzen Leben auf den macOS-Desktop.
Die native App läuft in der Menüleiste und lässt die Katzen laufen, schlafen,
mit einem Wollknäuel spielen und den Mauszeiger verfolgen.

## Das sind Carlos, Floki und Cooky

| Carlos | Floki | Cooky |
|:---:|:---:|:---:|
| ![Carlos in Sitzpose](Sources/CatCore/Resources/KAZZ/frames/Carlos/R/sit/00.png) | ![Floki in Liegepose](Sources/CatCore/Resources/KAZZ/frames/Floki/R/loaf/00.png) | ![Cooky in Standpose](Sources/CatCore/Resources/KAZZ/frames/Cooky/R/stand/00.png) |

- **Carlos** ist warmgrau getigert, mit dunklen Streifen, heller Schnauze und
  grünen Augen.
- **Floki** trägt fast schwarzes Fell mit kühlem Lichtsaum und hat zwei grüne
  Augen.
- **Cooky** hat blaugraues Fell mit dunkelblauen Streifen, eine helle Schnauze
  und goldgelbe Augen.

Die Bilder zeigen Einzelbilder aus den tatsächlich verwendeten Animationen. Die
lokalen Bildvorlagen werden nicht im Repository veröffentlicht.

## Screenshots

Die Aufnahmen zeigen das mitgelieferte **KAZZ-Trio-Bewegungsstudio**, nicht die
macOS-App: oben Carlos, in der Mitte Floki und unten Cooky. Das Studio dient
zur Vorschau der importierten Grafiken und Bewegungsphasen.

![Die drei Katzen in der Standpose im KAZZ-Trio-Bewegungsstudio](docs/screenshots/kazz-trio-stand.png)

![Die drei Katzen in einer Rennphase im KAZZ-Trio-Bewegungsstudio](docs/screenshots/kazz-trio-rennen.png)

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
- **Katzen:** Carlos, Floki und Cooky einzeln ein- oder ausblenden. Die Auswahl
  bleibt beim Neustart erhalten; auch keine Katze ist möglich. Ohne gespeicherte
  Auswahl sind Carlos und Floki aktiv, Cooky kann zugeschaltet werden.
- **Aktivität:** Fünf Stufen von ruhig bis hyperaktiv; beim ersten Start ist
  Stufe 3 eingestellt. Die Einstellung wird gespeichert und beeinflusst die
  Auswahl und Dauer der Verhaltensweisen. Die horizontalen Schritte erfolgen
  gemeinsam mit den Animationsbildern: im Mittel 80 Punkte pro Sekunde beim
  Gehen und rund 333 beim Rennen.
- **Mausverfolgung:** Standardmäßig aktiviert und gespeichert. Bei Mausbewegung
  kann eine wache Katze dem Zeiger auf einer vorhandenen Standfläche folgen;
  nach vier Sekunden ohne Mausbewegung kehrt sie zur Routine zurück. Die
  Geschwindigkeit und das Anhalten hängen vom Abstand ab. Andere Katzen warten,
  während eine Katze verfolgt. Ist der Schalter aus, ist auch **Mit Mauszeiger
  spielen** deaktiviert.
- **Wollknäuel-Spielrunden:** Standardmäßig aktiviert und gespeichert. Bei
  ausreichendem Platz beginnt nach zufällig 45–120 Sekunden eine gemeinsame
  Spielrunde mit einer wachen Katze. Ziehen oder Ausschalten beendet eine
  laufende Runde sofort. Es gibt höchstens ein Wollknäuel gleichzeitig.
- **Anklicken und ziehen:** Eine Katze mit der Maus aufnehmen und absetzen.
  Transparente Bildbereiche sollen Klicks zur darunterliegenden App durchlassen.
- **Fenster als Landeplätze:** Optional aktivieren und eine Katze nahe einer
  Fensteroberkante absetzen. Verschwindet das Fenster, etwa im Vollbildmodus,
  kehrt die Katze zum unteren Rand der sichtbaren Bildschirmfläche zurück. Die
  Einstellung wird gespeichert.
- **Beim Anmelden starten:** Optional über macOS verwaltet. macOS kann eine
  Bestätigung in den Systemeinstellungen verlangen.

Die Katzen können zwischen waagerecht angrenzenden Bildschirmen mit gleicher
sichtbarer Bodenhöhe wechseln; andere Bildschirmkanten bilden eine Grenze.
Sie sitzen, stehen, liegen, schlafen, blinzeln und strecken sich. Gelegentlich
rennen und springen sie. Für Putzen und Getragenwerden gibt es keine eigenen
Animationsgrafiken; dafür erscheinen Sitz- oder Standposen. Bei aktivierter
macOS-Einstellung **Bewegung reduzieren** zeigt die App nur Stand-, Sitz- und
Liegeposen; Mausverfolgung und Spielzeug sind vorübergehend ausgesetzt.

## Tests

```sh
swift test
```

Die automatisierten Tests prüfen unter anderem alle 528 Katzenbilder, das
Manifest, Framewechsel und Fußkontakte, Ruheübergänge, Bewegungen in ganzen
Schritten, Maus-Hysterese, Trefferzeitpunkt und Ballphysik. Sie simulieren
nicht den vollständigen App-Timer mit echten Fenstern und Bildschirmen und
ersetzen keinen Desktoptest.

## KAZZ-Konzept und Umsetzungsstand

Das aktuelle Trio-Konzept und seine Vorschau liegen unter `vonGPT/KAZZ-Trio`;
`KAZZ-Trio-Handbuch.html` beschreibt die **Zielversion**, nicht ausschließlich
die bereits implementierten Funktionen. Die App lädt das Manifest und 528
exportierte 160 × 160 Einzelbilder aus `Sources/CatCore/Resources/KAZZ` als
SwiftPM-Ressourcen. Links- und Rechtsansichten sind separat gezeichnet und
werden nicht gespiegelt. Das Manifest liefert Frame-Zahlen, Frame-Dauern,
Schleifen und Schrittweiten; der Sprite-Anker liegt bei (80, 148).

Walk legt 64 Punkte in 800 ms zurück, Run 160 Punkte in 480 ms. Die Sprung- und
Lande-Frames enthalten die Höhe bereits im Bild; zusätzliche horizontale Bewegung
gibt es dabei nicht. Übergänge zwischen Stehen, Sitzen, Liegen und Schlafen
werden vorwärts beziehungsweise rückwärts abgespielt. Das Spielzeug wird in
einem eigenen, klickdurchlässigen Panel gezeichnet; der Pfotenhieb löst den
Treffer über das Manifest aus.

In einem früheren Entwicklungsstand wurden unter anderem Pause, Ziehen,
transparente Klickbereiche, Fenster-Landeplätze, Mausjagd, Anmeldestart,
Vollbild und ein Wechsel zwischen zwei Monitoren manuell geprüft. Diese
Prüfungen ersetzen keine vollständige Desktop-Abnahme der aktuellen Änderungen. Der
Monitorwechsel ist nur für waagerecht angrenzende Bildschirme gleicher
Bodenhöhe vorgesehen und kann je nach macOS-Konfiguration und Spaces variieren.
Systemschlaf und Wechsel der aktiven Benutzersitzung pausieren die Zeituhr;
eine zuverlässige Erkennung jedes verdeckten Desktops oder Sperrzustands ist
nicht zugesichert.

Für den aktuellen Stand wurden Mausverfolgung und eine Wollknäuelrunde mit
einer separaten Test-App auf dem Desktop beobachtet. Randfälle mit mehreren
Monitoren, Fensterkanten, Spaces und reduzierter Bewegung sind dabei nicht
vollständig visuell abgenommen worden.

## Datenschutz

Die Katzen sind nur grafische Darstellungen. macKAZZ verändert keine
Desktop-Dateien oder Icons und steuert weder Maus noch andere Apps. Für
Fenster-Landeplätze verwendet die App Fenstergeometrie, keine Fensterinhalte.
Die Vorlagenfotos bleiben lokal und werden zur Laufzeit nicht benötigt.
