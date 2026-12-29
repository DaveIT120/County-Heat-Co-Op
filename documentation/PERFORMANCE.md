# Leistung

Das Spiel wird vom **Prozessor** gebremst, nicht von der Grafikkarte: Der Renderer schickt jedes MeshInstance3D einzeln an die Grafikkarte, und das läuft auf einem einzigen Kern. Entscheidend ist darum die Zahl der Draw Calls (F3 im Spiel), nicht die Zahl der Dreiecke.

## Regeln

- Unbewegte Teile am Ende des Aufbaus mit `static_merge.gd` zusammenfassen: `merge(wurzel, [bewegliche Teile], zellgröße)`. Bewegliches in die Liste oder mit `set_meta("keep_live", true)` markieren.
- `Merge.plain(wurzel)` (und `plain_skin()` für einzelne Meshes) fasst alles Einfarbige zu **einem** Mesh zusammen, auch über verschiedene Materialien hinweg: Farbe steckt in den Eckpunkten, Rauheit und Metall in den UVs. Materialien, die sich später ändern (Blinker, Lampen, Lack), brauchen `material.set_meta("live",true)`, sonst wirkt die Änderung nicht. Ein Knoten mit zehn Boxen kostet damit einen Draw Call statt zehn.
- Kleinteile werfen keinen Schatten (`sim_lod.gd`, `_limit_speck`). Figuren haben dafür eine eigene einfache Schattenform.
- Wiederholte Suchen über alle Türen, Autos oder Ziele auf Bilder verteilen (Beispiel `_open_doorway` in `field_site.gd`). Wartezeiten in Physikbildern zählen, nicht in Millisekunden.
- Was außerhalb des Bilds und über 30 m weg ist, rechnet nur jeden dritten Schritt (`SimLod.aside`, in `SimLod.step` schon eingebaut; nie, solange Mitspieler da sind). Neue Figuren und Fahrzeuge darum über `SimLod.step` laufen lassen.
- Einen Wagen zu versetzen kostet so viel, weil er rund 70 Teile hat. Geparkte Fahrzeuge schlafen nach einer Sekunde (`field_car.gd`, `_resting`); wer einen neuen Zustand einbaut, der sie wecken soll, trägt ihn dort ein.
- In Innenräumen kleine Zellen (7–14 m) nehmen, weil höchstens 8 Lampen je Mesh wirken.
- `sim_lod.gd` blendet Teile aus, die kleiner als etwa 1,3 Pixel wären. Figuren sind ausgenommen.
- Räume außerhalb der Karte brauchen eine eigene Sichtweite (siehe `FAR` in `underground_bar_config.gd`).
- Körper mit vielen Kollisionsformen nie einfach weit versetzen: Die Physik prüft alles auf dem Weg. Züge, Bahnen und Busse stehen nur bis 20 m um einen Spieler in der Physik (`SOLID_RANGE`), der Fahrplan läuft ohne sie. KI-Autos erkennen Busse über `vehicle_ahead()`.
- Teures Aufbauen (Räume, Figuren) auf Bilder verteilen, höchstens eins pro Bild.
- Figuren in der Nähe behalten immer ihr volles Modell. Keine Ersatzfiguren wegen Gedränge.

- Figurenlogik läuft über `SimLod.per_frame()` höchstens einmal je gezeichnetem Bild. Unter 60 FPS rechnete Godot sie sonst doppelt und dreifach und hielt das Spiel dadurch langsam.
- Etagen bleiben nach dem letzten Besuch 15 s stehen (`ROOM_LINGER`), Einrichtung wird nur bis 72 m gezeichnet.
- `hud.gd`: Was sich jedes Bild ändert, gehört in `_draw_live()`, alles andere in `_draw()`.
- Physik ist **Jolt** (Projekteinstellungen). Körper dürfen nicht ungleichmäßig skaliert sein (siehe `_fit_collider()` beim Boss).
- Nachtlicht (`county_lighting.gd`, `county_light_volumes.gd`): Häuser, Scheinwerfer, Taschen- und Handylampen sind projizierte Quader, zusammen vier Draw Calls und keine echten Lampen. **Keine Lampen an einzelne Autos, Räume oder Figuren hängen**: ohne Schatten scheinen sie durch Wände, und der Renderer erlaubt nur acht je Mesh (sonst flackert es).
- Licht bleibt in seinem Raum und kommt nur durch offene Türen (`night_house.gdshader`, nächstes Haus). Raumgrenzen liegen in der Mitte von Wand und Decke, nie auf einer sichtbaren Fläche.
- Schatten wirft nur Sonne oder Mond (dasselbe Licht); im Haus ist der Mondschatten aus.

## Messen

- `tests/perf_compare.gd`: 15 feste Kameras, Zeit und Draw Calls; mit `BILDER=ordner` je ein Bild zum Vergleichen.
- `leistung.log`: Aus dem Editor gestartet schreibt das Spiel alle 10 s Bilder pro Sekunde, Ort, Draw Calls und Rechenzeiten in den Projektordner (`fps_counter.gd`, nicht im Git).
- `tests/deck_bench.tscn` mit F6 starten: feste Kamerafahrt, Ergebnis in `deck_report.txt`.
- `tests/profile_report.gd`: Bericht auf echter Hardware.
- `tests/boss_always_visible.gd`, `tests/bar_view_distance.gd`, `tests/transit_jump.gd`, `tests/physics_engine.gd`: Regressionstests.
- `tests/clothing_first_person.gd`: Ärmel, Handschuhe und Licht auf Händen und Waffe.
- `tests/first_person_arms.gd`: Arme der Ich-Ansicht berühren sich bei keiner Waffe und Bewegung.
- `tests/night_lighting.gd`: Nachtlicht, Verstecken im Dunkeln und die Zahl echter Lichter.
- `tests/benchmark_simulation.gd` zeigt headless in Godot 4.5 immer rund 6,9 ms (Bremse des Headless-Betriebs). Mit `--fixed-fps 60` starten.

## Exportiertes Spiel statt Editor

Aus dem Editor gestartet läuft jede Skriptzeile mit Überwachung. Dieselbe Szene (Innenstadt, rund 100 Figuren) braucht exportiert etwa ein Drittel weniger Rechenzeit. Zum Spielen auf dem Steam Deck darum exportieren: **Projekt → Exportieren → Linux (Steam Deck) → Projekt exportieren**, „Mit Debug exportieren“ ausschalten. Beim ersten Mal lädt Godot dafür die Exportvorlagen (rund 1,3 GB). Das Ergebnis liegt in `bin/`, Spielstände bleiben dieselben, `leistung.log` liegt daneben.

## Geprüfte Einstellungen

- Render-Thread `separate`: stürzt mit diesem Projekt ab.
- Forward+ (Vulkan): läuft, die Beleuchtung sieht aber dunkler aus und müsste neu abgestimmt werden.
- Blut und Körperteile (`county_gore.gd`): zwei MultiMeshes für die ganze Stadt, also höchstens zwei Draw Calls. Flug, Aufschlag, wachsende Lachen und Verschwinden rechnen `blood_splat.gdshader` und `blood_bits.gdshader` aus der Uhr; Strahlen gibt es nur im Moment des Treffers. **Keine Partikelsysteme, Decals oder RigidBodies für einzelne Stücke anlegen.** Abgerissene Arme und Beine sind die ohnehin vorhandenen Teile der Leiche.
- Verletzte, Hinrichtungen und Zeugen (`county_execution.gd`): ohne Verletzte und ohne Tatort läuft nichts. Die Zeugensuche prüft einen Tatort je 0,12 s, das Ziel zum Würgen wird nur geduckt gesucht.
- Leichen (`county_bodies.gd`, `county_ragdoll.gd`): bleiben liegen, bis alle Spieler über 200 m weg sind, höchstens 24. Eine ruhende Leiche ist eingefroren und zu zwei Meshes verschmolzen (ein Teil je Bild, damit nichts ruckelt); wird sie aufgehoben, kommen die Einzelteile zurück. Bei neuen Anbauteilen an Figuren prüfen, dass `_bake()` sie mitnimmt.
- Blut sind bis zu 14000 flache Scherben (`SPLATS`, rund 1100 je Totem) in einem MultiMesh, ohne `discard` und ohne Textur. Sie landen über mehrere Physikschritte verteilt (`SPLATS_PER_STEP`), je Schritt unter 0,5 ms. Flecken auf Figuren rechnet `crew_body.gdshader` mit, ohne zusätzlichen Draw Call.
- Polizeisuche (`county_population.gd`): Suchpunkte werden je Haus einmal berechnet (`_search_plan`) und je Beamten nur beim Etappenwechsel neu gewählt. Alle Rechner kommen aus Uhr und Seriennummer auf denselben Punkt, also nichts Zufälliges einbauen. Eine Fahndung schickt zwei Beamte je Wagen (`PURSUIT_CREW`).
- Leuchtendes, das im dunklen Zimmer sichtbar bleiben soll (Laser), braucht ein durchsichtiges Material mit `render_priority` über 0, sonst dunkelt das Nachtlicht es mit ab.
- Verkehr (`county_road_traffic.gd`): rund 0,5 ms je Schritt bei 14 Autos. Die Wagen kommen aus einem Vorrat, der schon im Startmenü entsteht, und sind zu rund 30 statt 170 Teilen verschmolzen (`_fuse`), ab 34 m ein Draw Call. Keine Fahrzeugphysik, bis jemand einsteigt (`_release`). Prüfung: `tests/civilian_traffic.gd`, zu zweit `tests/traffic_coop.gd`.
- Wege abseits der Straße (`county_rough_drive.gd`): rund 0,6 ms je Weg, höchstens einer je Bild; gefundene Hindernisse bleiben gemerkt.

- Verkehrskontrolle (`county_traffic_stop.gd`): ohne laufende Kontrolle nur ein Vergleich je Spieler, ob sein Wagen gerade eine Haltelinie überfährt. Prüfung: `tests/traffic_stop.gd`, zu zweit `tests/traffic_stop_coop.gd`.
- Nachschub für leere Häuser (`county_newcomers.gd`): Der Host sieht einmal je Sekunde nach, es gibt dafür keine zusätzlichen Figuren über `MAX_ACTIVE` hinaus. Prüfung: `tests/newcomers.gd`.

- Leichenverstecke (`county_body_storage.gd`): je Art ein Mesh für den Korpus und eins für den Deckel, draußen nur im Umkreis von 85 m gebaut, höchstens drei je halbe Sekunde. Gesucht wird nur, wenn jemand eine Leiche trägt oder eine versteckt ist. Prüfung: `tests/body_storage.gd`, zu zweit `tests/body_storage_coop.gd`.
- Ich-Ansicht bei Hinrichtungen: zwei unsichtbare Klötze (`view_holdout.gdshader`) radieren Hände hinter dem Opfer aus, nur solange die Hinrichtung läuft.
- Gegenstandsbilder (`item_pictures.gd`): je Gegenstand ein kleines eigenes Bild, einmal gezeichnet, höchstens eins je Bild; danach kostet es nichts mehr. Die große Ansicht (`item_inspect.gd`) rechnet nur, solange sie offen ist.
- Leichenteile stoßen auf Ebene 4096 aneinander (`FLESH_LAYER`), aber nur, bis die Leiche nach rund zwei Sekunden einfriert. Meshes ohne Punktliste (Ärmel) bekommen beim Verschmelzen eine, sonst wären sie unsichtbar. Prüfung: `tests/player_death.gd`.
- Einsatzwagen zieht nur der Host ab (`_dismiss` in `county_population.gd`). Täte es jeder für sich, liefen Meldungen des Hosts ins Leere ("Node not found").
