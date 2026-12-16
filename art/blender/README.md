# Blender-Quellen – Zentralamt („Das Uhrwerk“)

Alle Modelle sind in Blender 5.3 gebaut und werden per Skript erzeugt. Die `.blend`-Dateien enthalten jedes Teil
als eigenes Objekt zum Bearbeiten. Beim Export werden die Teile pro Drehpunkt zu einem Mesh zusammengeführt.

| Datei | Inhalt | Export nach |
|---|---|---|
| `heist_hero_props.blend` / `heist_props.py` | Uhrwerk-Zahnräder + Pendel, Kranich-Tresortür, Maulwurf, Goldenes Werk | `heist_central/models/heist_{clockwork,vault_door,drill,golden_work}.glb` |
| `heist_interior.blend` / `heist_interior.py` | Schreibtisch, Stuhl, Bankerlampe, Rechenmaschine, Buch, Papierkorb, Archivregal, Karteischrank, Sortierer, Bank, Vitrine, Porträts, Rollleiter, Ventilator, Kronleuchter, Hallensäule, Baluster, Pfosten, Theke, Büste, Wandlampe | `heist_interior.glb` |
| `heist_exterior.blend` / `heist_exterior.py` | Fenster (3 Höhen), Portalsäule, Portaltür, Zifferblatt mit 3D-Ziffern, Wachturm, Pförtnerhaus, Laterne, Sanduhr-Brunnen, Fahnenmast | `heist_exterior.glb` |
| `heist_van.blend` / `heist_van.py` | Vespers Van: Karosserie mit Innenraum, Rad, Schiebetür, Hecktüren | `heist_van.glb` |
| `make_textures.py` | Kachelbare Detail- und Normal-Texturen (16 Ebenen) | `heist_central/textures/surface_{detail,normal}.png` |
| `kit.py` | Gemeinsame Hilfsfunktionen (Koordinaten im Godot-System über `gd(x, y, z)`) | – |

## Neu exportieren

```
blender -b -P art/blender/heist_interior.py -- heist_central/models/heist_interior.glb art/blender/heist_interior.blend
python art/blender/make_textures.py heist_central/textures
```

## Regeln

- Die Namen der Teile sucht der Code (`blender_models.gd`, `central_*.gd`, `vesper_van.gd`). Nicht umbenennen.
- Materialnamen bestimmen die Texturebene (`MATERIAL_LAYERS` in `heist_central/blender_models.gd`). Glas und leuchtende Materialien bleiben unverändert.
- Fehlt eine `.glb`, bauen die Skripte automatisch wieder ihre Box-Variante. So bleibt das Spiel lauffähig.
- Wiederholte Möbel werden über `Models.slot()` gesammelt und je Modell als MultiMesh gezeichnet.
