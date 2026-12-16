# Blender-Quellen – Zentralamt („Das Uhrwerk“)

| Datei | Inhalt |
|---|---|
| `heist_hero_props.blend` | Editierbare Szene (Blender 5.3): Uhrwerk-Zahnräder + Pendel, Kranich-Tresortür, Maulwurf-Bohrer, Goldenes Werk. Jedes Teil ist ein eigenes Objekt. |
| `heist_props.py` | Baut die Szene per Skript neu und exportiert die `.glb`-Dateien. |
| `preview.py` | Rendert Vorschaubilder (Cycles) aus der `.blend`. |

## Export nach Godot

Die Spiel-Modelle liegen in `heist_central/models/*.glb` und werden über `heist_central/blender_models.gd` geladen.
Fehlt eine `.glb`, bauen die Skripte automatisch wieder ihre Box-Variante.

```
blender -b -P art/blender/heist_props.py -- heist_central/models art/blender/heist_hero_props.blend
```

Beim Export werden die Teile pro Drehpunkt zu einem Mesh zusammengeführt (wenige Draw Calls).
Namen, die der Code sucht, nicht umbenennen: `Zahnrad_A`–`D`, `Pendel`, `Tresortuer`,
`Frame`, `Motor`, `Bit`, `Cooling`, `Fan`, `Lamp`, `Ring_Aussen`, `Ring_Mitte`, `Ring_Innen`.

Achsen: Das Skript schreibt Koordinaten im Godot-System (`gd(x, y, z)`), damit die Maße 1:1 zu den GDScript-Buildern passen.
