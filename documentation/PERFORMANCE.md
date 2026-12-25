# Leistung

Das Spiel wird vom **Prozessor** gebremst, nicht von der Grafikkarte: Der Renderer schickt jedes MeshInstance3D einzeln an die Grafikkarte, und das läuft auf einem einzigen Kern. Entscheidend ist darum die Zahl der Draw Calls (F3 im Spiel), nicht die Zahl der Dreiecke.

## Regeln

- Unbewegte Teile am Ende des Aufbaus mit `static_merge.gd` zusammenfassen: `merge(wurzel, [bewegliche Teile], zellgröße)`. Bewegliches in die Liste oder mit `set_meta("keep_live", true)` markieren.
- In Innenräumen kleine Zellen (7–14 m) nehmen, weil höchstens 8 Lampen je Mesh wirken.
- `sim_lod.gd` blendet Teile aus, die kleiner als etwa 1,3 Pixel wären. Figuren sind ausgenommen.
- Räume außerhalb der Karte brauchen eine eigene Sichtweite (siehe `FAR` in `underground_bar_config.gd`).
- Körper mit vielen Kollisionsformen nie einfach weit versetzen: Die Physik prüft alles auf dem Weg. Züge, Bahnen und Busse stehen nur bis 20 m um einen Spieler in der Physik (`SOLID_RANGE`), der Fahrplan läuft ohne sie. KI-Autos erkennen Busse über `vehicle_ahead()`.
- Teures Aufbauen (Räume, Figuren) auf Bilder verteilen, höchstens eins pro Bild.
- Figuren in der Nähe behalten immer ihr volles Modell. Keine Ersatzfiguren wegen Gedränge.

## Messen

- `tests/perf_compare.gd`: 15 feste Kameras, Zeit und Draw Calls; mit `BILDER=ordner` je ein Bild zum Vergleichen.
- `tests/profile_report.gd`: Bericht auf echter Hardware.
- `tests/boss_always_visible.gd`, `tests/bar_view_distance.gd`, `tests/transit_jump.gd`: Regressionstests.
- `tests/benchmark_simulation.gd` zeigt headless in Godot 4.5 immer rund 6,9 ms (Bremse des Headless-Betriebs). Mit `--fixed-fps 60` starten.

## Geprüfte Einstellungen

- Render-Thread `separate`: stürzt mit diesem Projekt ab.
- Forward+ (Vulkan): läuft, die Beleuchtung sieht aber dunkler aus und müsste neu abgestimmt werden.
