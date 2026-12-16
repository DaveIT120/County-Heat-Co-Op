# Das Uhrwerk · Zentralamt für Statistik

Das Zentralamt liegt nordwestlich der Stadt. Die Zufahrt zweigt an der Westautobahn bei X/Z −760/−350 ab. Auf der Karte steht eine Uhr am Gelände.

## Mission

Vesper bietet den Auftrag in der Underground Bar ab Vertrauensstufe 1 an. Am Van melden sich alle verbundenen Spieler bereit. Sobald die gesamte Crew am Van ist, wird es Nacht. Im Zentralamt patrouilliert dann das Wachpersonal mit Taschenlampen. Danach folgt die Abstimmung am Planungstisch. Bei Gleichstand entscheidet die Stimme des Auftraggebers. Nach der Bestätigung kann der Auftraggeber die restliche Fahrt überspringen. Der Van hält dann am gewählten Einstieg und dessen Ablauf beginnt.

| Einstieg | Ablauf |
| --- | --- |
| A · Die Lieferung | Mit Lieferpapieren zum Ladehof fahren. |
| B · Der Kanal | Das Gitter öffnen, den Kanal durchqueren und am Nordgarten aussteigen. |
| C · Der blinde Fleck | In der Dunkelphase beide Zaunfelder durchtrennen und über die Leiter auf die Westgalerie gelangen. |
| D · Die Seilrutsche | Vom Hügel das Seil zum Uhrturm spannen. Ab Alarmstufe 2 fährt der Van zum Lieferantentor. |
| E · Laut | Den Glockenschlag am Haupttor verdrahten und den Alarm auslösen. |

Das Gewölbe ist über die Kellertreppe im Nordwesten der Halle zugänglich. Die Sicherung variiert zwischen Dietrich, Zahlencode und blauer Ausweiskarte. Vom Gewölbe aus wird der Maulwurf mit drei Bauteilen aus dem Van aufgebaut. Der Tresor öffnet, sobald der Bohrer fertig ist und der Chronometer-Schlüssel vom besiegten Kranich eingesetzt wurde. Kranich kann im Uhrturm oder zunächst im Gewölbe auftauchen. Der Kampf findet auf dem Dach statt. Rote Ringe warnen vor Explosionsmünzen, blaue vor Zeitmünzen. Nach dem Kampf führt die Dachluke zurück zum Gewölbe. Das Goldene Werk muss von Hand zum Van gebracht werden. Beim Ablegen oder nach dem Verlust eines Trägers kann die Crew das Werk wieder aufnehmen.

Kleine goldene Lichtpunkte markieren die jeweils nutzbaren Ziele direkt in der Spielwelt. Sie verblassen zwischen 13 und 27 Metern und werden von undurchsichtigen Flächen verdeckt. Während Zwischensequenzen blenden sie aus.

Die Ausstattung des Gebäudes lädt, sobald sich ein Spieler dem Zentralamt auf 160 m nähert. Ab 180 m Entfernung wird sie wieder entladen. Fassade, Treppen, Gewölbe und Turm bleiben als feste Struktur bestehen.

## Einzelspieler-Befehle

| Befehl | Wirkung |
| --- | --- |
| `/heist go` | Vor das Haupttor springen. |
| `/heist inside` | Besichtigung starten und vor dem Südportal in der Halle beginnen. |
| `/heist reset` | Besichtigung oder Debug-Versuch beenden und zum Haupttor zurückkehren. |
| `/heist unlock` | Vespers Vertrauensstufe 1 für den Auftrag freischalten. |
| `/heist start a` | Einen Versuch nach dem gewählten Einstieg starten. `a` bis `e` wählen. |

## Entwicklungstests

Die Befehle sind für eine separate Testumgebung mit eigenem Godot-Benutzerdatenordner gedacht. Der Routentest schreibt Auszahlungen und Missionsfortschritt in das dort aktive Profil.

```powershell
godot --headless --path . --script res://tests/heist_uhrwerk_routes.gd
godot --headless --path . --script res://tests/heist_uhrwerk_canal.gd
godot --headless --fixed-fps 60 --path . --script res://tests/heist_central_regression.gd
godot --path . --resolution 1280x720 --script res://tests/render_heist_central.gd
```

Der Routentest nutzt den Missionsablauf vom Angebot bis zur Auszahlung für alle fünf Einstiege. Er setzt die Spielfigur an Interaktionspunkte und beschleunigt Fahrt, Minispielzeit und Zwischensequenzen. Der Kanaltest läuft mit einer Kollisionskapsel durch den Kanal. Der Geometrietest prüft Gelände, Tore, Uhr und Treppenwege. Der Renderlauf speichert Ansichten als `uhrwerk_*.png` im Godot-Benutzerdatenordner.
