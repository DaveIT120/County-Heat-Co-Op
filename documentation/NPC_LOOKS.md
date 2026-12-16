# NPC-Aussehen: Gesichtszüge, Uniform-Vielfalt, Leichen

## Gesichtszüge (`crew_face.gd`)

Jede Crew-Figur (`crew_model.gd`) bekommt beim Bauen einen Knoten `FaceDetail` am Kopf:

- **Immer:** Pupillen mit Glanzpunkt, Lider (Blinzeln alle 2–6 s, manchmal doppelt), Mundwinkel und offener Mund für Stimmungen.
- **Stimmungen:** `neutral`, `smile`, `angry`, `fear`, `pain`, `sleep`, `dead`.
  - Setzen über `body.expression = &"fear"`. Leer heißt automatisch: wütend beim Zielen, sonst neutral.
  - `city_resident.gd` setzt die Stimmung aus dem Zustand: tot, flieht oder ergibt sich (Angst), getroffen (Schmerz), zielt (Wut), schläft.
- **Zufallsmerkmale** (nur wenn `appearance.detail_seed` gesetzt ist, also bei NPCs, nicht bei Spielerprofilen):
  - Bart: keiner, Stoppeln, Schnurrbart, Vollbart, Kinnbart
  - Augenhöhe und -abstand, Nasengröße, Mundbreite, Brauendicke und -neigung
  - Sommersprossen, Leberfleck, Wangenröte
  - bei grauem Haar Falten und graue Brauen
  - 35 % der NPCs schauen freundlich (Lächeln statt neutral)
- Die Grundblöcke des Gesichts bleiben unverändert. `bar_cast/cast_style.gd` (`friendly_face`) blendet `FaceDetail` aus und zeichnet eigene Gesichter.

## Polizei, Militär, SWAT

- Haut, Augen, Haare (soweit unter Mütze oder Helm sichtbar), Gesichtsform und Statur kommen aus dem Figuren-Generator (`county_profiles.gd`, Seed aus dem NPC-Namen). Die Uniformfarben bleiben fest.
- **Zufällige Details** (`crew_model._uniform_variety`):
  - Dienstgrad-Streifen 0–3
  - Namensschild
  - Polizei: Sonnenbrille 18 %
  - Militär: Tarnstreifen 35 %, Schutzbrille auf dem Helm 40 %
  - SWAT: Brillenband 50 %
- **Helme** (`crew_model._build_helmet`): kantiger Gefechtshelm statt Kugel, mit abgestufter Schale, Schirm, Seiten- und Nackenschutz, Kinnriemen und Helmband. Militär mit Tarnflecken, SWAT schwarz mit Visier.
- **Auch mit Gesicht:** Autofahrer, Bus- und Bahnfahrer sowie Fahrgäste.

## Leichen (`county_ragdoll.gd`)

- `build(..., source)` kopiert die Meshes der Figur in 10 Ragdoll-Teile, jeweils in der letzten Pose:
  - Rumpf mit Hüfte
  - Kopf (mit Haaren, Mütze oder Helm und Gesicht)
  - Ober- und Unterarme
  - Ober- und Unterschenkel
- Die Gelenke sitzen an den Pivots der Figur. Das Gesicht wird auf `dead` gestellt (Augen zu, Mund offen).
- `county_population._spawn_corpse` bekommt zusätzlich den Pfad des NPCs. Jeder Rechner baut die Leiche aus seiner eigenen Kopie der Figur.
  - Ist die Figur gerade weit weg und hat keinen Körper, baut `city_resident.corpse_model()` einen temporären.
  - Spieler-Leichen nutzen `player.model`.
- Ohne Quelle gibt es die alte Einheitspuppe als Rückfall.

## Tests

- `tests/npc_corpse_looks.gd`: Gesichtsmerkmale, Blinzeln, verschiedene Gesichter, Leiche mit Farben der Figur, Ragdolls für Polizei, Militär und SWAT, entfernte Figuren, zwei verschiedene Polizisten
- `tests/render_npc_faces.gd`: Gesichter-Raster (Zivil, Uniformen, Stimmungen) nach `/tmp/face_*.png`
- `tests/render_npc_corpse.gd`: lebend vs. Leiche nach `/tmp/corpse_row.png`
