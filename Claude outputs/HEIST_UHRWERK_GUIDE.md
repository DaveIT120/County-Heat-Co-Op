# Heist-Guide für Codex: „Das Uhrwerk“ – Zentralamt für Statistik

> **Für Codex.** Das ist die vollständige Bauanleitung für die erste große, handgebaute Heist-Mission von *County Heat Co-Op*.
> Lies zuerst Abschnitt 0 und 1. Danach baust du die Mission in den Meilensteinen aus Abschnitt 17.
> Wo hier Zahlen stehen (Maße, Zeiten, Farben, Kamerapositionen), sind sie die Vorgabe. Weichst du ab, dann nur, wenn es im Spiel nachweislich besser aussieht oder technisch nötig ist. Schreib den Grund dann in `documentation/HEIST_UHRWERK.md`.
>
> **Konzeptbild:** Dominik schickt dir das Konzeptbild mit (isometrischer Schnitt durch ein altes Amtsgebäude mit Uhrturm, Holzgalerien, roten Säulen, Schreibtischreihen, Teppich und Archivregalen). Es ist die **Stilvorlage für Architektur und Stimmung**. Der Schriftzug auf dem Bild wird nicht übernommen. Das Gebäude heißt im Spiel **„Zentralamt für Statistik“**, intern `heist_central`.

---

## Inhaltsverzeichnis

0. [Kurzfassung](#0-kurzfassung)
1. [Projektregeln und Leitplanken](#1-projektregeln-und-leitplanken)
2. [Ort auf der Karte und Gelände](#2-ort-auf-der-karte-und-gelände)
3. [Architektur des Zentralamts (nach Konzeptbild)](#3-architektur-des-zentralamts-nach-konzeptbild)
4. [Farbpalette, Materialien, Licht und Ton](#4-farbpalette-materialien-licht-und-ton)
5. [Questlinie: Freischaltung, Ablauf, Zustände](#5-questlinie-freischaltung-ablauf-zustände)
6. [Vesper und der schwarze Van](#6-vesper-und-der-schwarze-van)
7. [Die vier Einstiegswege](#7-die-vier-einstiegswege)
8. [Sicherheit: handplatziert, kein Algorithmus](#8-sicherheit-handplatziert-kein-algorithmus)
9. [Custom NPCs](#9-custom-npcs)
10. [Der Boss: Direktor Aurel Kranich](#10-der-boss-direktor-aurel-kranich)
11. [Quest-Items (nur in dieser Mission)](#11-quest-items-nur-in-dieser-mission)
12. [Der große Tresor und „Der Maulwurf“](#12-der-große-tresor-und-der-maulwurf)
13. [Flucht](#13-flucht)
14. [Cinematic-System und Animationsstandard](#14-cinematic-system-und-animationsstandard)
15. [Alle Cinematics Shot für Shot](#15-alle-cinematics-shot-für-shot)
16. [Multiplayer, Speichern, Fehlerfälle](#16-multiplayer-speichern-fehlerfälle)
17. [Dateistruktur und Meilensteine](#17-dateistruktur-und-meilensteine)
18. [Debug-Befehle und Tests](#18-debug-befehle-und-tests)
19. [Abnahme-Checkliste](#19-abnahme-checkliste)

---

## 0. Kurzfassung

- **Wo:** Nordwestlich der Stadt, außerhalb des Stadtrings. Eine neue Zufahrt zweigt am Knick der Westautobahn bei Welt-XZ `(-760, -350)` ab (gelbe Linie auf Dominiks Karte). Das Gelände ist von einem doppelten Gitterzaun umgeben.
- **Was:** Ein altes, prunkvolles Amtsgebäude mit Uhrturm. Innen gibt es eine dreistöckige Archivhalle mit Holzgalerien, unten einen Tresorkeller.
- **Wer schickt dich:** Vesper (Barbesitzer, `bar_cast/characters/vesper.gd`). Die Quest gibt es erst ab **Vertrauensstufe 1 bei Vesper** (`bar_cast/cast_affection.gd`, `level("vesper") >= 1`).
- **Ablauf:**
  1. Auftrag in der Bar (Cinematic)
  2. Vesper fährt die Crew im **schwarzen Van** hin. Im Van wählt die Crew einen von **4 Einstiegswegen**, jeder mit eigenem Cinematic.
  3. Drinnen: Sicherheitssystem umgehen oder laut werden.
  4. **Riesenbohrer „Der Maulwurf“** am Tresor aufbauen und verteidigen.
  5. **Boss Direktor Kranich** (eigene Lebensleiste, Intro-Cinematic, 3 Phasen) muss **sterben**. Er trägt den Chronometer-Schlüssel, ohne den die Zeitsperre des Tresors nicht aufgeht.
  6. Zielobjekt **„Das Goldene Werk“** aus dem Tresor holen und zum Van tragen.
  7. Flucht-Cinematic im Van.
  8. Ende in der **Underground Bar** (Abschluss-Cinematic mit Vesper).
- **Qualität:** Die Cinematics sind das Herzstück. Jede Einstellung ist unten mit Zeitcode, Kamera, Brennweite, Bewegung, Figurenanimation, Ton und Untertitel beschrieben. Stil: wie die vorhandenen Cinematics, also schwarze Balken oben und unten und der Untertitel im unteren Balken.

---

## 1. Projektregeln und Leitplanken

1. **`documentation/AGENTS.md` gilt.** Lokal arbeiten, Working Tree prüfen, bestehende Änderungen erhalten, lokal verifizieren. GitHub nur auf ausdrückliche Anweisung.
2. **Alle Texte im Spiel sind Deutsch.**
3. **Host ist autoritativ.**
   - Questzustand, Alarmstufe, Boss-HP, Bohrfortschritt, Item-Spawns und Cinematic-Starts entscheidet nur der Server.
   - Clients schicken Anfragen per RPC (`any_peer`). Der Host prüft Distanz, Zustand und Besitz und verteilt das Ergebnis.
   - Muster wie in `bar_cast/bar_cast.gd` (`request` → `_handle`, `_publish` / `_receive_state`, `sync_peer`).
4. **Kein Raum-Algorithmus.** Das Zentralamt ist **komplett handgebaut**: feste Räume, feste Möbel, feste Wachen, feste Kameras, feste Laser. Die prozeduralen Systeme aus `county_building.gd`, `county_room_layout.gd`, `county_floor_plan.gd` und `county_security.gd` (`_stream_sites`, `_install_floor`) werden hier **nicht** benutzt. Wiederverwenden darfst du **Bausteine**:
   - `prop_mesh.gd` (`Props.box`, `Props.solid_box`, `Props.material`, `Props.area`, `Props.pivot`, `Props.compact_boxes`)
   - `crew_model.gd` für alle Figuren
   - `city_resident.gd` für kampffähige NPCs (`health`, `receive_shot`, `receive_strike`, `suffer`)
   - `county_vision.gd` für Sichtkegel
   - `county_ragdoll.gd` für Leichen
   - `field_audio.gd` für Sounds
   - `county_train_cinematic.gd` und `bar_cast/bar_drinks.gd` als Vorlage für Cinematics
5. **Vorlage für ein handgebautes Gelände außerhalb der Stadt ist `county_military_base.gd`.** Übernimm von dort:
   - `SITE`-Rechteck und `FLOOR`-Höhe
   - Geländeabflachung in `county_landscape.gd` (`Airbase.SITE.grow(35)` …)
   - Bäume aussparen (`Airbase.SITE.grow(8)`)
   - Stadtgrundstücke aussparen (`county_city.gd` Zeile ~623)
   - Kartenmarker (`county_map.gd` `POIS` / `landmarks`, `county_map_pin.gd`)
   - Einbindung in `coop.gd` (`setup`, `reset_session`, `sync_peer`)
6. **Entfernbarkeit.** Die Mission hängt an Vesper aus dem optionalen Paket `bar_cast/`. Deshalb:
   - Alles Missionsspezifische liegt in **`heist_central/`**.
   - `coop.gd` lädt `heist_central/heist_central.gd` nur, wenn die Datei existiert (wie `CAST_PATH` in `county_underground_bar.gd`).
   - Ohne `bar_cast/` gibt es keinen Questgeber. Das Gebäude steht dann verschlossen da. Die Mission lässt sich nur per Debugbefehl starten.
   - Vesper-Modell und Texte kommen über `bar_cast`. Fehlt der Ordner, fällt der Van-Fahrer auf eine neutrale Figur „Fahrer“ zurück.
7. **Leistung.**
   - Geometrie mit `Props.compact_boxes` zusammenfassen.
   - Innenräume erst bauen, wenn ein Spieler weniger als 220 m entfernt ist **und** die Quest aktiv ist. Außenhülle, Zaun und Turm stehen immer (Fernsicht `visibility_range_end` 1400 m für die Hülle, 120 m für Kleinteile).
   - Mindestens 60 FPS auf Dominiks PC in der vollen Halle mit Alarm.
8. **Keine echten Personen, Marken oder fremden Logos.** Das Konzeptbild liefert nur Stil und Raumaufteilung.

---

## 2. Ort auf der Karte und Gelände

### 2.1 Position

Dominik hat den Ort auf der Karte eingekreist: nordwestlich vom Stadtrand, oberhalb der obersten Häuserreihe, mit einer Zufahrt vom westlichen Autobahnbogen.

Grundlagen aus dem Code:

- Stadtgrenze: `county_roads.gd` → `CITY_BOUNDS := Rect2(-690,-490,1380,980)`.
- Die Westautobahn (`county_roads.gd` Zeile ~52, Breite 11) läuft `(-1040,-150) → (-760,-350) → (-440,-170)`. Der Knick bei **`(-760,-350)`** ist der Anschlusspunkt.

| Element | Welt-XZ | Größe |
|---|---|---|
| **Gelände (Zaun innen)** | `SITE := Rect2(-640, -665, 250, 140)` → x −640…−390, z −665…−525 | 250 × 140 m |
| Hauptgebäude (Grundfläche) | Mitte `(-515, -600)`, Längsachse West–Ost | 72 × 46 m |
| Uhrturm | Nordostecke des Gebäudes, Mitte `(-488, -618)` | 12 × 12 m, 46 m hoch |
| Haupttor (Südwest) | `(-628, -528)` | 10 m breit |
| Ladehof / Lieferanteneinfahrt (Süd) | `(-470, -528)` | 8 m breit |
| Regenwasserauslass (Kanal-Einstieg) | außerhalb des Westzauns `(-665, -610)` | Rohr Ø 1,6 m |
| Hügel für die Seilrutsche | außerhalb Nordost `(-360, -700)` | Kuppe ~14 m über `FLOOR` |
| Treffpunkt Van (Flucht) | je nach Einstieg, siehe 13.2 | – |

**Prüfen, bevor du baust:**
- Schreib einen kleinen Headless-Check, der prüft, dass `SITE.grow(15)` kein Stadtgrundstück, keine Straße (`roads.reserved`), keine Bahntrasse und keine Station (`station.reserves_landscape`) schneidet.
- Kollidiert etwas, verschiebe das ganze Gelände in 10-m-Schritten nach Norden (−z), bis alles frei ist. Bleib dabei sichtbar an Dominiks Markierung.
- Danach Kartenscreenshot mit `/map` vergleichen.

### 2.2 Gelände abflachen

- `const FLOOR := <Höhe>`: Taste `county_landscape._natural_height` an 9 Punkten im `SITE` ab, nimm den Median und runde auf 0,5 m. Trag den Wert als Konstante ein.
- In `county_landscape.gd` genau wie bei der Airbase:
  - `SITE.grow(30).has_point(p)` → `FLOOR`
  - Übergang `lerpf(FLOOR, height, smoothstep(0, 90, distance))`
  - Bäume in `SITE.grow(8)` aussparen
  - **Ausnahme:** Der Hügel Nordost `(-360,-700)` bleibt natürlich. Er muss mindestens 12 m höher als `FLOOR` sein, sonst hebst du ihn mit einer weichen Gaußkuppe (Radius 45 m) an.
- Stadtlose: in `county_city.gd` dieselbe Bedingung wie bei der Airbase mit `HeistCentral.SITE.grow(15)`.

### 2.3 Zufahrt

- Neue Straße in `county_roads.gd` per `_route([...], 7)`:
  `(-760,-350) → (-715,-420) → (-668,-482) → (-636,-515) → (-628,-528)`
- Asphalt wie die übrigen Landstraßen. Am Abzweig Leitpfosten und ein Schild auf einem Pfosten: weiße Schrift auf Dunkelgrün, **„Zentralamt für Statistik – Zufahrt nur mit Genehmigung“**.
- Zweiter, schmaler Wirtschaftsweg (Breite 5, Schotter `#8a826f`): `(-636,-515) → (-560,-512) → (-470,-520)` zum Ladehof-Tor. Er läuft außen am Südzaun entlang.

### 2.4 Zaun („umrahmt mit Gittern“)

- **Doppelter Zaun**:
  - Außenzaun auf der `SITE`-Kante.
  - Innenzaun 3 m weiter innen. Dazwischen ein Kiesstreifen, auf dem Streifenwachen laufen.
- **Felder:**
  - Höhe 3,6 m. Pfosten alle 3 m: 0,12 × 0,12, Farbe `#2f3336`.
  - Maschendraht als Textur-Quads mit Alpha-Scissor, Maschen 6 cm, Farbe `#9aa3a6`, Kollision als dünne `solid_box` 0,06 m.
  - Oben Y-Ausleger mit 3 Lagen **Stacheldraht**: dünne Zylinder `#6d6f6c` mit kleinen Würfelstacheln alle 12 cm.
  - Unten ein Betonsockel 0,3 m (`#8b8a84`), damit man nicht drunter kriecht.
- **Tore:**
  - Haupttor: zweiflüglig, Schiebetor auf Schiene, 10 m. Daneben ein Pförtnerhäuschen (3 × 3 × 2,8 m, Fenster rundum, Schranke).
  - Ladehof-Tor: einflüglig, 8 m.
  - Beide werden im Lockdown von roten Rundumleuchten markiert und verriegelt.
- **Wachtürme** in allen 4 Ecken: Stahlgerüst 9 m, Kanzel 3 × 3 m mit Suchscheinwerfer (`SpotLight3D`, Kegel 14°, Reichweite 80 m). Der Scheinwerfer schwenkt nachts in einer langsamen 8er-Bahn (Periode 21 s, Phasen pro Turm versetzt).
- **Schwachstellen** (Spielmechanik, absichtlich):
  1. **Nordwest, Zaunfeld 7:** Der Scheinwerfer von Turm NW ist kaputt. Er flackert, und alle 9 s ist er 3 s ganz aus. Hier kann man mit dem Gitterschneider (Weg C) durch.
  2. **Westseite:** Der Regenwasserauslass führt unter beiden Zäunen durch (Weg B).
  3. **Süd:** Das Ladehof-Tor öffnet für Lieferungen mit gültigen Papieren (Weg A).
  4. **Luftweg:** Der Uhrturm überragt alles (Weg D).
- Kollisionsebene des Zauns wie Gebäudewände. Spieler können ihn **nicht überklettern**. `/fly` bleibt für Debug erlaubt.

### 2.5 Außenanlage innerhalb des Zauns

- **Ehrenhof** vor dem Haupteingang (Süd):
  - Kopfsteinpflaster `#77736b` mit Fugenlinien.
  - Rondell mit Brunnen (Ø 6 m), in der Mitte eine steinerne Sanduhr-Skulptur (2,2 m).
  - Zwei Fahnenmasten mit dunkelroten Fahnen ohne Wappen.
- **Ladehof** (Südost): Rampe 1,2 m hoch, Rolltor 4 × 4 m in den Keller, Paletten, ein Gabelstapler (statisch), zwei Müllcontainer.
- **Parkplatz** (Südwest, hinter dem Haupttor): 8 Stellplätze, 3 geparkte Dienstlimousinen in Schwarz.
- **Garten** (Nordseite): beschnittene Hecken 1,4 m (`#2f4a2f`), Kieswege, Laternen im Gründerzeitstil. Der Kanal-Schacht B endet hier unter einem Gullydeckel.
- **Beleuchtung nachts:** gelbliche Laternen `#ffd9a0`, 2,2 Energie, Reichweite 9 m, alle 14 m entlang der Wege.

---

## 3. Architektur des Zentralamts (nach Konzeptbild)

### 3.1 Gesamtbild

- Ein **altes Amtsgebäude der Gründerzeit**: helle Putzfassade, rotbraune Holzgalerien, dunkelrote Säulen, Holzdielen, große Sprossenfenster.
- Der markante **Uhrturm** mit vier Zifferblättern sitzt an der Nordostecke.
- Innen ist alles **eine riesige, offene Archivhalle** über drei Ebenen, wie im Konzeptbild: Man schaut vom Erdgeschoss bis unters Dach, die Galerien laufen U-förmig um den Luftraum, und eine große Mitteltreppe führt nach oben.

Koordinaten in diesem Abschnitt sind **lokal zum Gebäude-Node** (`Node3D` „Zentralamt“ bei Welt `(-551, FLOOR, -623)`):
- +X nach Osten (Länge 72 m)
- +Z nach Süden (Tiefe 46 m)
- y = 0 ist Fußboden EG

**Geschosshöhen:**

| Ebene | Fußboden y | Deckenhöhe | Name im Spiel |
|---|---|---|---|
| UG | −5,5 | 4,8 | „Gewölbe“ |
| EG | 0 | 6,0 (Halle offen bis Dach) | „Archivhalle“ |
| 1. OG | 6,0 | 5,0 | „Galerie“ |
| 2. OG | 11,0 | 5,5 | „Direktion“ |
| Dach | 16,5 | – | Flachdach mit Brüstung, Oberlichter |
| Turm | bis 46,0 | – | „Uhrwerk“ (Uhrenkammer bei 30–38 m) |

### 3.2 Fassade

- Putz `#e6dccb`, Sockel aus Sandstein 1,2 m `#b9a88d`, Gesimse auf jeder Geschosskante (0,35 m vorstehend, `#d8cbb4`).
- Fenster:
  - EG und 1. OG hoch und schmal, 1,6 × 3,2 m.
  - 2. OG 1,6 × 2,6 m, Achsabstand 4,5 m.
  - Sprossen 4 × 3, Rahmen `#5b2f24`.
  - Glas: halbtransparent `#a9c3c8`, Alpha 0,35, mit leichtem Spiegelglanz.
- Haupteingang Süd, Mitte: Treppe mit 6 Stufen, Portal mit zwei Halbsäulen in Dunkelrot `#7a2a22`, Flügeltür 3 × 4,2 m aus Eiche `#6b3b28` mit Messingbeschlägen `#c9a24b`. Darüber eine Steintafel mit eingravierter Schrift **„ZENTRALAMT FÜR STATISTIK“** (Label3D, Serifenschrift, `#3a2a20`).
- Dach: flach, Brüstung 1,1 m. Drei große **Oberlichter** (je 8 × 5 m, Glas mit Eisensprossen) über der Halle. Sie lassen tagsüber Lichtkegel in die Halle fallen (siehe 4.3).

### 3.3 Der Uhrturm

- Schaft 12 × 12 m, Putz wie Fassade. Ab 28 m ein **Kranzgesims**, darüber die **Uhrenkammer** (28–38 m) mit **vier Zifferblättern** (Ø 4,2 m).
- **Zifferblatt:**
  - Weiß `#f2efe6`, Ring `#2b2b2b`, 12 römische Ziffern als Label3D.
  - Stundenzeiger 1,3 m, Minutenzeiger 1,9 m, schmiedeeisern mit Spitze.
  - **Die Zeiger zeigen die echte Spielzeit** (`world.clock`).
- Darüber ein **Pyramidendach** (Blech `#6f7470`) mit einer Wetterfahne in Sanduhrform.
- **Innen** (wie im Konzeptbild, oben rechts):
  - Eine offene Stahltreppe zickzackt im Schacht nach oben: 5 Läufe, Podeste an den Wänden, Geländer `#3b2a24`.
  - Oben die **Uhrwerkkammer**: ein riesiges Messing-Räderwerk (Zahnräder Ø 0,6–3,4 m, `#b08a3e` bis `#8a6a2e`), Pendel (8 m lang, Gewicht Ø 0,9 m), Gewichtsketten, Wellen zu allen vier Zifferblättern. **Alles dreht sich** (große Räder langsam, kleine schnell, Übersetzungen plausibel).
  - **Hier findet der Bosskampf statt** (Kapitel 10).
- Glocke: unter dem Dach eine Bronzeglocke (Ø 1,6 m, `#8c5a2b`). Sie schlägt zur vollen Stunde und in Cinematics.

### 3.4 Erdgeschoss – „Archivhalle“

Orientierung wie im Konzeptbild (Blick von Südwest):

1. **Hauptportal (Süd, Mitte):**
   - Windfang 4 × 3 m mit Doppeltür.
   - Dahinter links die **geschwungene Empfangstheke**: halbrunder Tresen, Radius 3,2 m, Höhe 1,05 m, Mahagoni `#6e2f25`, Deckplatte `#4a1f18`, darauf 3 grüne Bankerlampen, eine Klingel, Stempelkarussell, Formularstapel.
   - Hinter der Theke eine wandhohe **Archivregalwand** (8 m breit, bis Galeriehöhe) mit Rollleiter auf Messingschiene (die Leiter rollt in einem Cinematic).
   - Hier steht ein **Pförtner-NPC**.
2. **Saal der Schreibtische (Mitte):**
   - Ein großer **Teppich** 18 × 12 m (Ocker `#b08a52`, Bordüre `#7a5230`, Muster aus Rauten als Shader oder Texturatlas).
   - Darauf **4 Reihen × 4 Schreibtische** (1,6 × 0,8 × 0,78 m, Eiche `#7a4a2c`). Jeder Tisch trägt mit Zufallsvarianz aus festem Seed:
     - Aktenstapel, aufgeschlagenes Kassenbuch, Tintenfass mit Feder, Stempel, Briefbeschwerer
     - mechanische Rechenmaschine (Kurbel dreht sich bei Sachbearbeitern), Lochkartenstapel
     - Dazu ein Stuhl mit gepolsterter Lehne.
   - **Deckenventilatoren** (4 Flügel, Ø 1,4 m, Messingnabe) hängen an langen Stangen unter der Galerie und drehen langsam (0,7 U/s).
   - **Lochkartensortierer** (3 Stück, 1,2 × 0,6 × 1,3 m) mit animiertem Kartenauswurf.
3. **Mitteltreppe:**
   - Große, gerade Holztreppe in der Hallenmitte, 3 m breit, mit Podest auf halber Höhe (y 3,0), dann zwei Läufe gegenläufig zur Galerie.
   - Geländer mit gedrechselten Stäben (alle 0,15 m) und Handlauf `#5b2f24`.
4. **Westflügel (links):** Kleine Büros hinter Glaswänden (Sprossen), 4 Räume à 6 × 5 m. In einem ist der **Sicherheitsraum** (Monitore, Kameraschaltpult, Hauptschalter Alarm).
5. **Ostflügel (rechts):** **Lesesaal** mit langen Tischen, grünen Lampen, Zettelkasten-Schränken (Karteischränke mit 48 Schubladen, einzeln aufziehbar).
6. **Nordwand:** Ein **Treppenhaus zum Keller**, hinter einer Stahltür mit rotem Kartenleser. Daneben der **Lastenaufzug** (Gitterkabine, Scherengitter-Tür, fährt animiert), mit dem der Bohrer runterkommt.
7. **Rote Säulen:**
   - 8 Säulen Ø 0,7 m, Farbe `#8a2e24`, mit Kapitell und Basis `#c9a24b`.
   - Sie tragen die Galerie und laufen sichtbar bis unters Dach (wie im Konzeptbild die hohen roten Säulen rechts).

### 3.5 1. OG – „Galerie“

- U-förmige Galerie, 5 m tief, entlang West-, Nord- und Ostwand. Brüstung 1,05 m aus Holz mit gedrechselten Stäben.
- **Nordgalerie:** **roter Prunkteppich** 7 × 4 m (`#a8322a`, Bordüre `#e0b25a`, Medaillon in der Mitte). Darauf eine **Vitrinenreihe** mit „Statistik-Kuriositäten“: Rechenschieber, Messingglobus, alte Volkszählungsbücher. Kleine Wertsachen, die man klauen kann (Zusatzbeute).
- **Ostgalerie:** eine **polygonale Glasvitrinen-Insel** (wie im Konzeptbild rechts): 6-eckiger Pavillon aus Glas und Holz. Darin liegt die **Ausweiskarte Rot** (Direktion) bei einem Oberwachtmeister.
- **Westgalerie:** Bänke an der Brüstung, Porträts in Goldrahmen an der Wand (anonyme Amtsporträts, generisch gemalt), eine kleine Treppe in einem eigenen Schacht zum 2. OG West.
- Wandschmuck: Pinnwände mit Zetteln (Ostwand, wie im Konzeptbild), Landkarten, ein großes Wandgemälde einer Stadtansicht in Ocker.

### 3.6 2. OG – „Direktion“

- **Direktorenbüro** (Nordwest, wie im Konzeptbild oben links):
  - 12 × 9 m, großes Fenster, Bücherwand mit Leiter, Schreibtisch 2,4 × 1,1 m auf einem Podest, Ledersessel, Globus-Bar, Standuhr (pendelt).
  - Hinter einem Gemälde ein **Wandsafe** (Zusatzbeute plus Hinweis: Tresor-Zeitplan).
- **Vorzimmer** mit Sekretärin-NPC, Schreibmaschine (Tasten tippen sichtbar), Rohrpost-Station: Kapseln zischen durch Messingrohre, ein Ambient-Effekt.
- **Brücke zum Turm:** eine geschlossene Holzbrücke mit Fenstern (Nordost, y 11) führt zum Turmschacht. Die Tür hat ein **Zahlenschloss**. Der Code steht im Direktorenbüro auf einem Kalenderblatt, als Datum des Gründungstags **„17.04.“**, also Code `1704`.
- Galerieumlauf im Süden mit Blick runter in die Halle (Sniper-Spot für Wachen im Alarm).

### 3.7 UG – „Gewölbe“

- **Treppenhaus Nord** kommt in einem Vorraum mit Pförtnerloge (Panzerglas) an.
- **Korridor** 26 m lang, 3 m breit, Gewölbedecke (Tonnengewölbe aus Backstein `#7a4b35`, Fugen `#4a2e22`), Wandlampen im Käfig.
  - **Druckplatten** im Boden: 6 Platten, im Schachbrett, leicht dunklere Fliesen.
  - **Laserraster** auf zwei Höhen (0,4 m und 1,3 m), alle 4 m wechselnd an/aus mit 3-s-Takt.
- **Tresorraum** 14 × 12 m, Höhe 4,8 m:
  - Nordwand: die **Tresortür „Kranich-Tür“**: kreisrund, Ø 3,6 m, Dicke 0,9 m, Stahl `#5c6166` mit Messingring `#b08a3e`, 12 Riegelbolzen sichtbar am Rand. In der Mitte ein **großes Zeitschloss-Zifferblatt** (Ø 0,8 m), das mit dem Uhrturm verbunden ist: eine Welle läuft sichtbar die Wand hoch.
  - Die **Bohrposition** ist als Kreidemarkierung auf dem Boden zu sehen (Vesper hat sie auf den Plan gemalt).
  - Seitlich: Schließfachwände (je 6 × 10 Fächer). 8 davon lassen sich mit Dietrich öffnen: Zusatzbeute (Schmuck, Bargeldbündel, Inhaberpapiere).
- **Hinter der Tresortür:** die **Kammer des Goldenen Werks**, 6 × 6 m, rund. In der Mitte auf einem Steinsockel unter einer Glasglocke liegt **„Das Goldene Werk“** (siehe 11.8). Goldene Lichtstrahlen kommen aus Schlitzen in der Wand.
- **Lastenaufzug** endet im Vorraum (für den Bohrer).
- **Rolltor zum Ladehof** (Ostende Korridor): Fluchtweg nach dem Raub, öffnet nur von innen per Hebel.

### 3.8 Möbel- und Prop-Liste (Pflicht)

Alle Props werden in **`heist_central/central_props.gd`** als statische Builder-Funktionen gebaut, je Prop eine Funktion. Mindestqualität:
- Jedes Prop hat **mindestens 3 Detailebenen** (Grundkörper, Kanten/Leisten, Kleinteile).
- **Keine einfarbigen Riesenwürfel.**

| Prop | Maße (m) | Details |
|---|---|---|
| Schreibtisch Eiche | 1,6 × 0,78 × 0,8 | Schubladenblock rechts mit 3 Griffen, Zierleiste, Platte mit Lederauflage `#3e5a3a` |
| Bürostuhl | 0,5 × 0,95 × 0,5 | Polster `#5a2a22`, Messingnieten |
| Bankerlampe | 0,15 × 0,4 × 0,3 | grüner Glasschirm (emissive `#6fbf7a` 0,6), Messingfuß, OmniLight 0,4 / 2,5 m |
| Rechenmaschine | 0,32 × 0,2 × 0,3 | Kurbel (Pivot), Zahlenrollen |
| Lochkartensortierer | 1,2 × 1,3 × 0,6 | Ausgabefächer, animierte Karten |
| Archivregal | 2 × 3 × 0,45 | 6 Böden, Aktenordner in 5 Farben, Beschriftungsschilder |
| Rollleiter | 0,6 × 3,2 | Schiene, Rollen, rollt per Pivot |
| Karteischrank | 1,2 × 1,4 × 0,6 | 48 Schubladen, einzeln animiert aufziehbar |
| Vitrine | 1,4 × 1,1 × 0,6 | Glas, Messingrahmen, Inhalt |
| Deckenventilator | Ø 1,4 | 4 Holzflügel, rotiert |
| Standuhr | 0,6 × 2,2 × 0,4 | Pendel schwingt, tickt hörbar in 6 m |
| Rohrpost | Rohrnetz | Kapsel fährt alle 40 s mit Zischen |
| Porträt | 0,9 × 1,2 | Goldrahmen, gemalte Figur in Crew-Optik |
| Schreibmaschine | 0,45 × 0,2 × 0,4 | Typenhebel schlagen beim Tippen |

---

## 4. Farbpalette, Materialien, Licht und Ton

### 4.1 Palette (verbindlich)

| Rolle | Hex |
|---|---|
| Putz Fassade | `#e6dccb` |
| Sandstein | `#b9a88d` |
| Holz dunkel (Geländer, Rahmen) | `#5b2f24` |
| Holz mittel (Möbel) | `#7a4a2c` |
| Dielen | `#8a5a3a` mit Fugen `#5a3826` |
| Säulen rot | `#8a2e24` |
| Messing | `#c9a24b` / gealtert `#b08a3e` |
| Teppich Ocker | `#b08a52` |
| Prunkteppich Rot | `#a8322a` |
| Wände innen | `#d9cbb5` (oben), Lambris `#6e3a2a` bis 1,1 m |
| Gewölbe-Backstein | `#7a4b35` |
| Tresorstahl | `#5c6166` |
| Wachen-Uniform | `#2c3342` mit Messingknöpfen |
| Alarmrot | `#ff2a2a` |

### 4.2 Materialien

- Holz: Rauheit 0,72, leichter Spiegelanteil. Messing: Metallic 0,85, Rauheit 0,35. Glas: Alpha 0,3, Rauheit 0,05.
- **Dielen** als Shader mit Brettfugen alle 0,18 m, versetzten Stößen und leichten Farbschwankungen pro Brett (Hash aus Brettindex). Vorlage: `county_room_finish.gdshader`.
- **Teppich-Shader:** Rautenmuster, Bordüre, leichte Abnutzung in den Laufwegen (dunklere Bahnen zwischen den Tischen).

### 4.3 Licht

- **Tag:**
  - Drei **volumetrische Lichtkegel** aus den Oberlichtern, Staubpartikel (`CPUParticles3D`, 120 Partikel, sehr langsam, Größe 0,01–0,02, Alpha 0,25) in den Kegeln.
  - Fensterlicht `#fff1d6`.
- **Nacht:** Bankerlampen, Wandleuchten (Messing, Milchglas, `#ffd59a`), Mondlicht durch die Oberlichter (`#7f95b8`, schwach).
- **Alarm:**
  - Alle 14 m rote Rundumleuchten, rotierender `SpotLight3D` `#ff2a2a`.
  - Normales Licht dimmt auf 45 %.
  - Im UG schalten sich zusätzlich Notleuchten (grün) an.
- **Boss-Arena (Uhrwerk):** Licht kommt **durch die Zifferblätter von hinten** (warmes Gegenlicht `#ffd29a`). Dadurch werfen die Zahnräder lange Schatten in den Raum.

### 4.4 Ton

- Halle: **Tickgeräusch** der Standuhren, Papierrascheln, Rechenmaschinen-Rattern, Stempel-Klacken, entferntes Rohrpost-Zischen (alles per `field_audio.gd` mit Distanzabfall).
- Turm: tiefes Räderwerk-Mahlen (Loop), Pendelschlag alle 2 s, Glockenschlag zur vollen Stunde.
- **Musik** auf dem Bus **„Musik“** (siehe `default_bus_layout.tres`):
  - Schleichen: leiser Kontrabass und gezupfte Streicher, 84 BPM, 4/4, Uhr-Tick als Rhythmus.
  - Alarm: Tempo 132 BPM, Pauken und Blech.
  - Boss: Orgel, Chor und eine Glocke auf jeder Zählzeit 1.
  - Flucht: Gitarrenriff mit Bass.
- Wenn ihr keine Musikdateien habt: Platzhalter-Synth per `AudioStreamGenerator` oder Stille. **Trotzdem den Bus und die Zustandswechsel einbauen.**

---

## 5. Questlinie: Freischaltung, Ablauf, Zustände

### 5.1 Freischaltung

- Zuneigung wird **lokal pro Profil** in `bar_cast/cast_affection.gd` gespeichert (`affection.level("vesper")`).
- **Bedingung:** `level("vesper") >= 1`. Vesper bietet die Option **„Ein besonderer Auftrag“** an. Unter Stufe 1 ist die Option ausgegraut mit Tooltip: „Vesper vertraut dir noch nicht genug. (Vertrauen Stufe 1 nötig)“.
- Weil die Zuneigung beim Client liegt, schickt der Client beim Annehmen seinen Stufenwert mit. Der Host akzeptiert ihn (Koop-Spiel, kein Anti-Cheat nötig).
- **Text bei Vesper Stufe 1** in der Beziehungsansicht (`bar_cast.gd`, `_bond_view`) ändern von „Vesper vertraut dir ein Stück mehr“ zu **„Questlinie: Das Uhrwerk“**.

### 5.2 Questzustände (Host-autoritativ)

Ein Enum in `heist_central/heist_quest.gd`:

```
NONE            # niemand hat die Quest
OFFERED         # Cinematic C1 lief, Spieler hat Mappe
BOARDING        # Crew sammelt sich am Van vor der Bar
DRIVING         # Fahrt + Planungstisch (Routenwahl)
INFILTRATION    # Crew ist auf dem Gelände, Alarmstufe ≤ Verdacht
LOUD            # Alarm ausgelöst (kann aus INFILTRATION kommen)
DRILLING        # Maulwurf läuft
BOSS            # Bosskampf läuft
VAULT_OPEN      # Zeitsperre gelöst, Kammer offen
ESCAPE          # Goldenes Werk gehoben
EXTRACTED       # Van fährt los (Cinematic C9)
DEBRIEF         # zurück in der Bar (Cinematic C10)
COMPLETE
FAILED
```

**Reihenfolge der Ziele:**
- Bohren und Boss können in **beliebiger Reihenfolge** passieren.
- Der Tresor öffnet erst, wenn **beides** erfüllt ist: Maulwurf durch die Tür **und** Chronometer-Schlüssel ins Zeitschloss eingesetzt.
- Der Schlüssel droppt nur beim Tod des Bosses. Der Boss muss also sterben.

### 5.3 Zielanzeige (HUD)

Rechts oben unter der Uhr eine Questbox im Stil von `hud.gd` (Panel `#12191eef`, Text `#f3f2e9`, Akzent `#ffc46b`):

```
DAS UHRWERK
▸ Gelange auf das Gelände (Weg: Kanal)
  ○ Finde den Weg ins Gewölbe
  ○ Baue den Maulwurf auf
  ○ Töte Direktor Kranich
  ○ Öffne den Tresor
  ○ Bring das Goldene Werk zum Van
```

Erledigte Punkte bekommen ein ✓ und werden grau. Das aktive Ziel pulsiert sanft (Alpha 0,75 ↔ 1,0, 1,2 s). Dazu ein Wegpunkt per `world.waypoints.place()` auf das aktuelle Ziel.

### 5.4 Wer ist dabei

- Quest-Besitzer ist der Spieler, der annimmt. **Die Crew** sind alle Spieler, die beim Losfahren im Van sitzen. Bis zu 4 Spieler, Van hat 4 Plätze plus Fahrer.
- Spieler, die nicht im Van sitzen, sind nicht Teil der Mission. Für sie bleibt das Gelände verschlossen, und sie sehen keine Cinematics.

### 5.5 Belohnung

- Grundlohn **$18.000**, geteilt durch die Crew, plus Zusatzbeute (Schließfächer, Vitrinen, Wandsafe).
- **+120 Zuneigung bei Vesper** (`Affection.GAIN`-Mechanik erweitern um `"heist": 120`).
- Einmalig: Hut-Item „Vespers alter Zylinder“ (kosmetisch, nur für den Quest-Besitzer).
- Wiederholbar mit 1 Spieltag Cooldown, dann ohne Hut und mit 60 % Grundlohn.

---

## 6. Vesper und der schwarze Van

### 6.1 Der Van

- Neues Fahrzeug `heist_central/vesper_van.gd`. Optisch angelehnt an den Händler-Van aus `market_van.gd`, aber eigen:
  - Kastenwagen 5,2 × 2,1 × 2,3 m, Lack **tiefschwarz** `#0d0d10` mit Klarlack-Glanz (Rauheit 0,18).
  - Getönte Scheiben `#1a1d22`, Felgen dunkelrot `#5a1a16`, Chrom-Stoßstangen.
  - Seitlich eine dezente dunkelrote Zierlinie.
  - **Keine Aufschrift.**
- **Schiebetür rechts** (animiert, gleitet in 0,7 s nach hinten, mit Einrasten) und **Hecktüren** (zweiflüglig, schwenken 100°).
- Innen:
  - Zwei Sitzbänke längs, Kisten, Netz mit Ausrüstung.
  - Ein **Planungstisch**: ausklappbare Platte, darauf der Gebäudeplan auf Blaupapier mit Kreidemarkierungen und Stecknadeln.
  - Eine rote Schreibtischlampe, ein **Funkgerät** mit Kringelkabel.
- **Fahrzeug-Logik:**
  - Kein Spieler-Fahrzeug, Vesper fährt.
  - Die Fahrt läuft auf festen Spline-Pfaden (`Curve3D`) entlang der Straßen.
  - Federung und Neigung grob nach `field_car.gd`: leichtes Wanken in Kurven (Rollwinkel = Kurvenkrümmung × Geschwindigkeit × 0,018), Nicken beim Bremsen.

### 6.2 Vesper im Van

- Modell aus `bar_cast/characters/vesper.gd` (`dress()`): Zylinder, Hörner, Mantel, Flügel eingeklappt.
- Sitzpose: `crew_model.animate(... seat = 1.0, car_look = ...)`. Hände am Lenkrad über `_reach_hand`.
- **Zylinder** stößt fast ans Dach. Gag im Cinematic: er schiebt ihn beim Einsteigen schräg.
- Während die Crew drinnen ist, wartet Vesper **im Van am Treffpunkt**.
  - Idle: trommelt aufs Lenkrad (Finger-Pivot, falls vorhanden, sonst ganze Hand), schaut auf eine Taschenuhr, raucht aus dem Fenster (Modus −18 aus `cast_member.gd`).
  - **Funk-Kommentare** bei Questereignissen, als Untertitel unten mit Funkrauschen (Liste in 6.3).

### 6.3 Vespers Funksprüche (Untertitel, Deutsch)

| Ereignis | Text |
|---|---|
| Ankunft auf dem Gelände | „Ich warte hier. Lasst mich nicht zu lange warten, mein Tee wird kalt.“ |
| Erster Wachmann ausgeschaltet | „Leise. Das Amt hasst Lärm fast so sehr wie ich.“ |
| Kamera entdeckt Spieler | „Ihr wurdet gesehen. Zehn Sekunden, dann wird es laut.“ |
| Alarm | „Wunderbar. Jetzt kennt euch jeder. Holt das Werk und kommt zurück.“ |
| Maulwurf gestartet | „Der Maulwurf braucht Zeit. Haltet ihm den Rücken frei.“ |
| Maulwurf blockiert | „Er klemmt. Kühlmittel, nicht Gebete.“ |
| Boss erscheint | „Kranich. Er hat die Zeit dieser Stadt gezählt. Zählt ihm die Sekunden runter.“ |
| Boss tot | „Endlich Stille in diesem Turm. Nehmt ihm den Schlüssel ab.“ |
| Tresor offen | „Da ist es. Fasst es mit beiden Händen an. Es ist älter als euer Großvater.“ |
| Werk gehoben | „Raus. Jetzt. Ich habe den Motor laufen.“ |
| Spieler am Van | „Steig ein. Die Polizei hat keine Manieren.“ |

---

## 7. Die vier Einstiegswege

Die Crew wählt im Van am **Planungstisch** (Cinematic C3) einen Weg.

- UI: Die Blaupause liegt flach, die Kamera schaut von oben. **4 Karten-Pins** sind anklickbar.
- Jeder Pin zeigt eine Karteikarte mit Name, Beschreibung, Schwierigkeit (1–3 Uhren-Symbole), benötigtem Quest-Item und Startzustand.
- **Mehrere Spieler:** Jeder stimmt ab, die Mehrheit gewinnt, bei Gleichstand der Quest-Besitzer.
- Auswahl bestätigen: Vesper legt den Kreidekreis um den Pin, der Van fährt los.

| Weg | Name | Item (von Vesper) | Start | Eigenart |
|---|---|---|---|---|
| A | **„Die Lieferung“** | Gefälschte Lieferpapiere | Ladehof, versteckt in Kisten | Leisester Start, aber Ladehof-Wache in der Nähe |
| B | **„Der Kanal“** | Hydraulischer Gitterschneider | Gullydeckel im Nordgarten | Ganz unbemerkt, aber weit weg vom Ladehof |
| C | **„Der blinde Fleck“** | Gitterschneider + Steckleiter | Zaunfeld 7 NW | Zeitfenster am flackernden Scheinwerfer |
| D | **„Die Seilrutsche“** | Enterhakenwerfer | Dach des Uhrturms | Direkt bei der Boss-Arena, Rückweg lang |
| (E) | **„Laut“** – nur wenn A–D fehlschlagen oder per Abstimmung | Sprengladung „Glockenschlag“ | Haupttor | Sofort `LOUD`, mehr Wachen, aber Van steht direkt am Tor |

### 7.1 Weg A – „Die Lieferung“

- Der Van fährt zum Ladehof-Tor. Der Pförtner prüft die Papiere (**Cinematic C4-A**). Das Tor öffnet, der Van rollt rückwärts an die Rampe.
- Die Spieler steigen aus Holzkisten (Deckel heben, Animation) **im Ladehof**.
- Der Pförtner hat Verdacht, wenn ein Spieler in den ersten 20 s in seiner Sicht ist. Er kommt dann nachsehen.
- Treffpunkt Van für die Flucht: **Ladehof-Rampe**. Der Van bleibt drin, das Tor ist geschlossen.

### 7.2 Weg B – „Der Kanal“

- Der Van hält an der Landstraße beim Westauslass `(-665,-610)`. Die Crew klettert in das Betonrohr (Ø 1,6 m, Rost-Gitter davor).
- Gitter mit dem **Gitterschneider** öffnen: halten E, 4 s, Funkenregen, dann fällt das Gitter.
- **Tunnel** (60 m, geduckt, Wasser 15 cm mit Plätscher-Sound, Taschenlampen-Lichtkegel aus der Brust jedes Spielers, Ratten-Partikel als kleine Würfel, die weghuschen) bis zum Schacht. Leiter hoch, Gullydeckel hochstemmen (**Cinematic C4-B**).
- Treffpunkt Van: **Westauslass**. Der Van wartet außerhalb, Flucht durch den Kanal zurück oder durchs aufgesprengte Haupttor.

### 7.3 Weg C – „Der blinde Fleck“

- Der Van hält im Waldstück nordwestlich `(-675,-690)`. Die Crew schleicht zum Zaunfeld 7.
- Das Scheinwerfer-Flackern ist hörbar (Summen und Klicken).
- **Mechanik:**
  - Nur in der 3-s-Dunkelphase darf man schneiden.
  - Schneiden = 2 Felder × je 2,5 s, unterbrechbar, Fortschritt bleibt.
  - Wer im Licht steht, füllt den Verdachtsbalken des Turmwachmanns.
- Durch beide Zäune, dann Steckleiter an der Westfassade zum Fenster 1. OG Westgalerie (**Cinematic C4-C**).
- Treffpunkt Van: **Waldstück NW**. Der Van fährt beim Alarm vor das Loch im Zaun.

### 7.4 Weg D – „Die Seilrutsche“

- Der Van fährt auf den Hügel Nordost `(-360,-700)`. Ein Spieler schießt mit dem **Enterhakenwerfer** (Zielhilfe: Ziel muss das Turmdach-Gesims sein, grüner Ring) den Haken.
- Ein Seil spannt sich (Linie mit Durchhang als Kettenlinie). Alle rutschen nacheinander per Rolle zum Turm (**Cinematic C4-D**, nur beim ersten Spieler voll, danach 3-s-Kurzfassung für jeden weiteren).
- Start: auf dem Turmdach. Einstieg durch eine Dachluke direkt **über der Uhrwerkkammer**. Die Crew sieht den schlafenden Boss im Sessel zwischen den Zahnrädern, kann ihn aber nicht vor dem Intro angreifen (siehe 10.2).
- Treffpunkt Van: **Hügel NO**. Bei Alarm kommt der Van zum Ladehof-Tor und rammt es (Teil von C9).

### 7.5 Weg E – „Laut“

- Sprengladung „Glockenschlag“ am Haupttor anbringen. Vesper zählt per Funk runter: „Drei. Zwei. Glocke.“
- **Cinematic C4-E**, danach sofort `LOUD`.
- Treffpunkt Van: **Haupttor**.

---

## 8. Sicherheit: handplatziert, kein Algorithmus

Alle Positionen werden **fest in Daten** definiert (`heist_central/central_layout.gd`, Dictionaries mit lokalen Koordinaten).

### 8.1 Alarmstufen

| Stufe | Name | Wirkung |
|---|---|---|
| 0 | **Ruhig** | Wachen laufen Routen, Sachbearbeiter arbeiten |
| 1 | **Verdacht** | Eine Wache sucht (gelber Marker über dem Kopf, „?“). Nach 25 s ohne Sicht zurück zu Stufe 0 |
| 2 | **Alarm** | Glocken, rotes Licht, alle Wachen bewaffnet, Zivilisten fliehen zu den Ausgängen oder ducken sich unter die Tische (Animation) |
| 3 | **Lockdown** | 90 s nach Alarm: Stahlrollläden fallen vor die EG-Fenster (Animation 1,6 s mit Kettenrasseln), die Tore verriegeln, eine Verstärkungswelle kommt alle 60 s mit 4 Wachen durchs Haupttor. Polizei-Fahndung im Stadtgebiet startet (`county_crime.gd` nutzen) |

### 8.2 Wachen („Amtswache“)

**14 Wachen bei Ruhig**, Routen als geschlossene Wegpunktlisten mit Wartezeiten und Aktionen:

| # | Ort | Route / Verhalten |
|---|---|---|
| 1–2 | Haupttor-Pförtnerhaus | einer sitzt, einer steht an der Schranke |
| 3 | Ladehof | Rundgang Rampe ↔ Container, raucht an Container 2 (12 s) |
| 4–5 | Zaunstreifen | laufen gegenläufig um das ganze Gelände zwischen den Zäunen, Taschenlampe nachts |
| 6–9 | Wachtürme | stationär, Fernglas-Idle |
| 10 | EG Halle | Runde um die Schreibtischreihen, bleibt an Tisch 3 und 11 stehen (Gespräch) |
| 11 | EG Empfang | an der Theke |
| 12 | 1. OG | Galerie-Umlauf |
| 13 | Ostgalerie Vitrine | **Oberwachtmeister mit Ausweis Rot**, sitzt in der Vitrinen-Insel |
| 14 | UG Pförtnerloge | hinter Panzerglas, drückt bei Sicht sofort Alarm |

- **Sichtkegel:** wie `county_vision.gd`. Reichweite 18 m, halber Winkel 0,53 rad. Nachts mit Taschenlampe 24 m im Lichtkegel, sonst 9 m.
- **Ausschalten:**
  - Leise per Nahkampf von hinten (Würgegriff-Animation 1,6 s, siehe 14.6).
  - Oder mit schallgedämpfter Waffe.
  - Leichen können getragen und in Spinde gesteckt werden (Archivschränke im Westflügel).
  - Gefundene Leiche = Alarm.

### 8.3 Kameras (12 Stück)

- Fest an Wänden. Schwenk 70° in 6 s, Pause 1,5 s an den Enden.
- Modell wie in `county_security.gd` (Gehäuse, Linse, Halterung) plus rote Status-LED.
- Positionen: Haupttor 2, Ladehof 1, Ehrenhof 1, Halle 3 (auf Galeriehöhe), Galerie 2, Direktion 1, UG Korridor 2.
- **Sicherheitsraum (Westflügel):** Am Schaltpult kann man Kameras für 120 s auf Schleife setzen (Hebel, 3 s halten). Die Monitore zeigen dann Standbilder mit „WIEDERHOLUNG“-Overlay.
- Der **Störsender** (Quest-Item, siehe 11.5) legt Kameras in 12 m Umkreis für 45 s lahm.

### 8.4 Laser und Druckplatten (UG)

- Laser: sichtbare rote Strahlen, aus Rauch-Partikeln leicht flimmernd. Zwei Höhen, Takt 3 s. Ducken oder Springen passend.
- Druckplatten: Fliesen, die 2 cm nachgeben. Betreten = Verdacht 2 s, dann Alarm.
- **Hauptschalter** für Laser und Platten im Sicherheitsraum, aber nur mit **Ausweis Blau** (Wache 10 oder 11).

### 8.5 Türen und Schlösser

| Tür | Öffnen mit |
|---|---|
| Kellertreppe Nord | Ausweis Blau **oder** Dietrich-Minispiel (bestehendes `county_lock_dialog.gd`) |
| Direktion | Ausweis Rot |
| Brücke zum Turm | Zahlencode `1704` (Tastenfeld-UI wie `bank_keypad.gd`) |
| Rolltor UG → Ladehof | Hebel innen |
| Lastenaufzug | Schlüssel im Pförtnerhaus **oder** Kurzschließen am Schaltkasten (6 s, Funken) |

---

## 9. Custom NPCs

Alle auf `crew_model.gd` (Look) bzw. `city_resident.gd` (Kampf). Die Optik wird **von Hand** festgelegt, nicht über den Zufallsgenerator.

- **Amtswache:**
  - Dunkelblaue Uniform `#2c3342`, Messingknöpfe in 2 Reihen, Schirmmütze mit rotem Band, Schlagstock am Gürtel, Pistole im Holster.
  - Gesichter aus dem bestehenden Gesichtssystem, aber **feste Werte pro Wache**, damit sie wiederzuerkennen sind.
- **Oberwachtmeister (Wache 13):** dazu eine Schulterkordel in Gold und ein Schnurrbart (2 Blöcke). Trägt **Ausweis Rot** sichtbar an der Brust.
- **Sachbearbeiter (8 Stück):**
  - Ärmelschoner, Weste, Brille.
  - Arbeiten an den Tischen: Stempeln (Arm hebt und schlägt, 0,8 s), Kurbeln an der Rechenmaschine, Blättern.
  - Bei Alarm ducken sie sich unter den Tisch (Animation: Stuhl zurückschieben, abtauchen, Hände über den Kopf).
- **Sekretärin (Vorzimmer):** tippt Schreibmaschine. Sieht sie Spieler: drückt den Klingelknopf (Verdacht).
- **Pförtner:** Mütze, Zeitung.

**Leichen** behalten ihr Aussehen. Ragdoll mit denselben Farben (`county_ragdoll.build(..., jacket)`). Mütze fällt als eigener Körper herunter.

---

## 10. Der Boss: Direktor Aurel Kranich

### 10.1 Aussehen

- Groß und hager (`SCALE = Vector3(0.95, 1.15, 0.95)`), lange schwarze **Gehrock-Schöße**, Weste aus dunkelrotem Brokat `#5a1a1e`, Stehkragen, **Monokel** (Messingring mit Glasscheibe vor dem rechten Auge, Kettchen zur Weste).
- Graue, streng zurückgekämmte Haare. **Mechanischer linker Arm**: Messing, sichtbare Zahnräder im Unterarm, die sich beim Bewegen drehen.
- Auf dem Rücken ein **Uhrwerk-Gerät**: ein Gehäuse mit einem großen Zahnrad, das tickt. Daraus kommen Dampfwölkchen.
- Waffe: ein **Stockdegen**, der zur Kette aufklappt (siehe Phase 2), und eine schwere **Repetier-Flinte**.

### 10.2 Arena

- Die **Uhrwerkkammer** (y 30–38): rund um das Räderwerk ein 4 m breiter Laufsteg auf zwei Ebenen, dazwischen Leitern.
- Die vier Zifferblätter sind die Wände, mit Gegenlicht.
- **Zahnräder sind gefährlich:** Wer zwischen zwei kämmende Räder gerät, bekommt 40 Schaden und wird weggeschleudert.
- **Pendel:** 8 m, schwingt quer durch die Mitte (Periode 4 s). Trifft es dich, 30 Schaden und Rückstoß. **Phase 3** nutzt das.
- Der Boss schläft im Sessel zwischen den Rädern, bis das **Intro (C5)** auslöst:
  - (a) ein Spieler betritt die Kammer, **oder**
  - (b) der Maulwurf erreicht 50 %. Dann kommt Kranich runter ins Gewölbe, und die Arena ist der Tresorraum (alternative Arena, gleiche Attacken ohne Pendel, dafür mit den Lasern).

### 10.3 Lebensleiste (UI)

- **Oben in der Mitte**, 46 % Bildschirmbreite, Höhe 14 px, abgerundet 4 px.
- Hintergrund `#12191eef`, Füllung `#c23a2e`, dahinter eine **Nachlauf-Leiste** in `#ffc46b`, die verzögert schrumpft (0,4 s warten, dann 1,2 s lerp).
- Darüber der Name **„DIREKTOR AUREL KRANICH“** (Serif, 20 px, `#f3f2e9`, Letterspacing 2) und kleiner der Titel **„Hüter der gezählten Stunden“** (13 px, `#acb9bb`).
- Die Leiste ist in **3 Segmente** geteilt (Phasengrenzen bei 66 % und 33 %) mit dünnen Strichen. Beim Phasenwechsel blinkt das Segment weiß.
- Einblenden: von oben in 0,6 s mit Ease-out-back, wenn das Intro endet. Ausblenden: 1 s nach dem Tod.
- Für alle Crew-Mitglieder sichtbar, HP sind host-synchronisiert.

### 10.4 Werte

- HP: **2400 × (0,6 + 0,4 × Crewgröße)**. Solo 2400, zu viert 5280.
- Schadensaufnahme über `receive_shot`. Kopftreffer ×1,6. Rücken-Uhrwerk ×2,2 (Schwachstelle, leuchtet in Phase 2 orange auf).
- Er ist **nicht** mit einem Schlag tötbar. Die `uniform`-Logik von `city_resident.gd` muss für ihn aus sein, eigenes Schadensmodell.

### 10.5 Phasen und Attacken

Jede Attacke hat ein klares **Telegraph** (Vorwarnung mit Ton und Licht), damit sie fair ist.

**Phase 1 (100–66 %): „Die Prüfung“**

| Attacke | Telegraph | Wirkung |
|---|---|---|
| Flintenschuss | Kranich legt an, Monokel blitzt weiß, 0,7 s | 3 Schrotkugeln-Linien, je 14 Schaden |
| Stockhieb | Ausholen über die Schulter, 0,5 s | 25 Schaden, Kegel 2,5 m |
| Taschenuhr-Wurf | Er zieht die Uhr, sie tickt laut 3×, 1,2 s | Wirft sie, die Uhr explodiert in einem Zeitfeld (Ø 4 m, blau): Spieler darin bewegen sich 3 s mit 40 % Tempo |

**Phase 2 (66–33 %): „Die Stunde schlägt“** – beim Übergang **Mini-Cinematic** (4 s, siehe C5b)

- Stockdegen wird zur **Kettenpeitsche** (5 m Reichweite).
- **Glockenschlag:** Er zieht an einem Hebel, die Glocke schlägt. Schockwelle als Ring am Boden. Spieler müssen springen, sonst 30 Schaden und taumeln.
- **Wachen-Ruf:** 4 Amtswachen kommen über die Treppe (einmalig).
- Das Rücken-Uhrwerk leuchtet orange: **Schwachstelle**.

**Phase 3 (33–0 %): „Die letzte Minute“** – Übergang: **Mini-Cinematic** (3 s)

- Die Uhr läuft **rückwärts**: Zeiger rasen gegen den Uhrzeigersinn, die Räder drehen umgekehrt, das Licht wird rötlich.
- **Pendelsprung:** Kranich hängt sich ans Pendel und schwingt durch die Arena. Er schießt im Schwung. Treffer am Rücken-Uhrwerk während des Schwungs: 2 s Betäubung.
- **Zeitstopp:** Alle 30 s, 1,5 s Vorwarnung (ein hohes Sirren, der Bildschirm wird blassgrau). Dann frieren alle Spieler 1 s ein, er teleportiert per schnellem Schritt (Nachbilder in Halbtransparenz, 4 Kopien) hinter den nächsten Spieler und schlägt zu (35 Schaden).
- Ab 10 % HP: Er wird langsamer, hustet Dampf. Verzweiflungs-Hiebe ohne Pause.

### 10.6 Tod und Beute

- **Cinematic C8** (Tod). Danach liegt der **Chronometer-Schlüssel** auf dem Laufsteg, schwebt leicht und dreht sich, mit goldenem Glanz und Loot-Beam (`loot_beam.gd`).
- Der Leichnam bleibt liegen (Ragdoll in seinen Farben), Monokel und Kette fallen separat.

---

## 11. Quest-Items (nur in dieser Mission)

Alle Quest-Items haben:
- Seltenheitsfarbe **„Quest“** (neue Seltenheit, Rahmen `#c9a24b`, Text „Quest-Gegenstand“)
- **kein Verkauf, kein Ablegen außerhalb der Mission**
- Verschwinden bei Missionsende oder Fehlschlag
- Inventar-Icons in `inventory_icon.gd`, Modelle in `heist_central/central_items.gd`

| # | Item | Größe Raster | Modell | Nutzung |
|---|---|---|---|---|
| 11.1 | **Vespers Mappe** | 2×1 | Lederaktenmappe `#3a1a14`, Messingschnalle, Wachssiegel rot | Öffnet die Blaupause (Ansicht wie Karte, zeigt Gebäudeplan mit Kreidenotizen) |
| 11.2 | **Gefälschte Lieferpapiere** (A) | 1×1 | Klemmbrett mit Formular und Stempel | Automatisch am Ladehof-Tor |
| 11.3 | **Hydraulischer Gitterschneider** (B, C) | 3×1 | Gelber Körper `#e0b020`, schwarze Griffe, rote Klingen | E halten am Gitter, Animation 14.6 |
| 11.4 | **Enterhakenwerfer** (D) | 3×2 | Rohr mit Pistolengriff, Seiltrommel, dreizackiger Haken | Zielen + Schuss, Seil spannt sich |
| 11.5 | **Störsender „Taubstumm“** | 1×1 | Kästchen mit Teleskopantenne, LED grün | Einmal pro Etage werfen. 45 s Kamera-Aussetzer in 12 m |
| 11.6 | **Sprengladung „Glockenschlag“** (E) | 2×1 | Glockenförmige Haftladung, Zeitzünder mit Zifferblatt | Am Tor anbringen, 5 s Countdown |
| 11.7 | **Chronometer-Schlüssel** | 1×1 | Großer Messingschlüssel mit kleinem Zifferblatt im Griff (Zeiger laufen) | Ins Zeitschloss der Tresortür stecken |
| 11.8 | **Das Goldene Werk** (Ziel) | – (wird getragen) | Siehe unten | Zum Van bringen |
| 11.9 | **Ausweis Blau / Rot** | 1×1 | Messingplakette mit Lochkarte | Türen und Hauptschalter |
| 11.10 | **Kühlmittelkanister** | 1×2 | Blauer Kanister mit Schlauch | Maulwurf nachfüllen |
| 11.11 | **Ersatzbohrkopf** | 2×2 | Diamantbohrkrone Ø 0,5 m | Maulwurf reparieren |

### Das Goldene Werk (11.8)

- Ein **Kugelgehäuse aus Gold und Glas** (Ø 0,55 m) mit drei ineinander rotierenden Ringen (wie ein Gyroskop/Armillarsphäre). Im Kern ein langsam pulsierendes, warm-weißes Licht (`#fff2c2`, emissive 2,5, OmniLight 1,2 / 4 m).
- Die Ringe drehen sich unabhängig: 0,3 / 0,5 / 0,8 U/s auf drei Achsen. Leises, glockenhelles Summen in 5 m.
- **Tragen:**
  - Beide Hände. Keine Waffe, kein Sprint, 75 % Tempo, kein Springen über 0,6 m.
  - Animation: Arme vorne gebeugt, Objekt vor der Brust, leichtes Schwanken pro Schritt.
  - Mit Q ablegen (vorsichtiges Hinstellen, 0,8 s).
  - Wird der Träger getroffen, **fällt es nicht** runter, aber der Träger taumelt.
- Im Dunkeln verrät das Licht den Träger. Wachen sehen ihn auf **30 m**.

---

## 12. Der große Tresor und „Der Maulwurf“

### 12.1 Woher kommt der Bohrer

- Der **Maulwurf** liegt in 3 Teilen in Vespers Van (bei Weg A gleich im Ladehof; bei B, C, D, E bringt Vesper ihn per Funkruf an den Ladehof oder ans Haupttor, Anfahrt 40 s).
- Die drei Teile:
  - **Stativ** (2×3-Rasterteil, getragen wie das Goldene Werk, aber mit 85 % Tempo)
  - **Motorblock** (schwer, 70 % Tempo)
  - **Bohrkopf** (leicht, normale Tragepose)
- Transport ins UG: Treppe (langsam) oder **Lastenaufzug** (fährt 14 s; Animation des Scherengitters und Kabelrollen, Lichtstreifen der Etagen gleiten vorbei).

### 12.2 Aussehen „Der Maulwurf“

- Ein **gewaltiger Thermobohrer**, 2,8 m lang:
  - Industriegelb `#e0b020` mit schwarzen Warnstreifen (45°, je 8 cm), Nieten, Kühlrippen.
  - Seitlich ein Druckmesser mit zitternder Nadel.
  - Vorne die **Diamantbohrkrone** Ø 0,5 m, die rotiert.
  - Hinten ein **Lüfterrad** im Gitter, das sich dreht.
  - Dicke Schläuche zum blauen Kühlmitteltank.
  - Steht auf einem **Dreibein-Stativ** mit Spannketten zur Tür.
- Oben ein **Display** (Label3D, grün auf schwarz): Fortschritt in %, Temperatur, Status.
- Ein eingestanztes Maskottchen: ein kleiner Maulwurf mit Grubenhelm (Würfel-Pixel-Art auf einer Metallplakette).

### 12.3 Aufbau (interaktiv, mit Kamera-Moment)

1. **Stativ** auf die Kreidemarkierung stellen (Ghost-Vorschau blau, schnappt ein).
2. **Motorblock** aufsetzen (E halten 3 s, Animation: beide Arme heben, einsetzen, Bolzen drehen).
3. **Bohrkopf** einsetzen (E halten 2 s, Bajonett-Drehung 90°).
4. **Spannketten** an die Tür (2× E, Kettenrasseln).
5. **Hebel umlegen.** Ab hier ein kurzes **In-Engine-Kameramoment** (3 s, kein voller Cutscene-Schnitt, Spieler behalten Kontrolle nach 3 s): Kamera fährt seitlich an den Bohrer, der Motor heult hoch, die Funken sprühen.

### 12.4 Bohrphase (Verteidigung)

- Dauer **240 s** Grundzeit.
- **Funken- und Rauchpartikel:**
  - orangefarbene Funken, 200 Partikel/s, Schwerkraft, Abprallen vom Boden
  - grauer Rauch nach oben
- Der Bohrer **kann klemmen**: zufällig 2–3 Mal, nicht in den ersten 30 s, mindestens 45 s Abstand. Typen:
  - **Überhitzt:** Display rot, Dampf. Kühlmittelkanister holen (stehen 3 Stück im Vorraum, einer muss erst aus dem Ladehof). E halten 4 s am Tankstutzen.
  - **Bohrkopf stumpf:** kreischendes Geräusch. Ersatzbohrkopf aus dem Van (Vesper legt ihn bei Funkruf an den Treffpunkt). E halten 6 s.
  - **Strom weg:** Licht flackert. Sicherungskasten im Vorraum, Hebel umlegen 2 s.
- Während des Bohrens **Wellen von Wachen**, wenn `LOUD`: alle 40 s 3–5 Wachen aus Treppenhaus und Aufzug. Wenn noch leise: Der Bohrlärm erzeugt alle 20 s ein `hear()`-Ereignis mit 25 m Radius.
- Bei 50 %: Boss-Abstieg (siehe 10.2b), falls er noch lebt und nicht schon gekämpft wurde.

### 12.5 Durchbruch und Öffnen

- Bei 100 %: Die Bohrkrone bricht durch (Funken-Explosion, das Display zeigt „DURCHBRUCH“). Die **Riegelbolzen** fahren aber nicht ein. Es braucht den Chronometer-Schlüssel.
- Schlüssel einsetzen (E, 2 s, Drehung). Das Zeitschloss-Zifferblatt läuft durch, dann folgt **Cinematic C7** (Tresortür öffnet).

---

## 13. Flucht

### 13.1 Ablauf

- Sobald das Goldene Werk gehoben ist: Quest `ESCAPE`, sofort **Alarmstufe 3** (Lockdown) falls noch nicht. Alle Wachen jagen den Träger. Die Polizei rückt mit 3 Streifenwagen an (`county_crime.gd`).
- Wegpunkt zum Treffpunkt des gewählten Wegs (13.2).
- Erfolg = **Werk im Van** (Träger drückt E an der Schiebetür, das Werk wird auf einen Samtsockel im Van gestellt) **+ Boss tot + alle lebenden Crew-Mitglieder im Van** (oder 30 s Countdown, nachdem das Werk drin ist; wer nicht drin ist, bleibt zurück, bekommt aber den Anteil).
- Dann **Cinematic C9** und danach **C10** in der Bar.

### 13.2 Treffpunkte

| Einstieg | Treffpunkt | Fluchtweg |
|---|---|---|
| A | Ladehof-Rampe (innen) | Van durchbricht das Ladehof-Tor in C9 |
| B | Westauslass (außen) | Durch den Kanal zurück. Das Werk passt geduckt durch, Tempo 60 % |
| C | Loch im Zaunfeld 7 | Van steht direkt am Loch |
| D | Ladehof-Tor (Van rammt es, Teil des Funkspruchs) | Van im Ladehof |
| E | Haupttor (gesprengt) | Van am Tor |

---

## 14. Cinematic-System und Animationsstandard

### 14.1 Technik (verbindlich)

- Ein Basismodul **`heist_central/heist_cinematic.gd`**: wiederverwendbarer Player für **Shot-Listen**. Vorbild ist `county_train_cinematic.gd`. Er übernimmt dessen Look:
  - **Schwarze Balken oben und unten**: Höhe `minf(viewport_size.y * 0.098, 84.0) * smoothstep(0, 1, blend)`, Einblenden mit `blend = move_toward(blend, 1, delta * 3.1)`. Farbe Schwarz (Bar-Drink-Cinematic nutzt `Color.BLACK`, First-Person-Letterbox `#070b0e`, nimm **Schwarz**).
  - **Untertitel** zentriert im unteren Balken, Schriftgröße 19, Farbe `#f3f2e9`, Sprecher fett vorangestellt („**Vesper:** …“). Ein- und Ausblenden 0,25 s.
  - **Fade-Rect** für Schwarzblenden.
  - Eigene `Camera3D` mit `make_current()`. Am Ende zurück zur Spielerkamera (First oder Third Person, je nach `player.third_person`).
  - `world.set_train_view(true/false)` blendet HUD und FPS aus und ein.
- **Eingabe gesperrt** (`player.input_enabled = false`), Spieler unverwundbar während Cinematics. Auch die Wachen pausieren: KI auf `process_mode = DISABLED` oder ein Flag.
- **Shot-Format** (Daten, nicht Code), Beispiel:
  ```gdscript
  {"t": 0.0, "len": 3.2,
   "cam": {"from": Vector3(...), "to": Vector3(...), "look_from": Vector3(...), "look_to": Vector3(...),
           "fov_from": 38.0, "fov_to": 34.0, "ease": "in_out_cubic", "roll": 0.0, "shake": 0.0,
           "dof_far": 0.0, "dof_near": 0.0},
   "caption": {"who": "Vesper", "text": "…", "at": 0.4},
   "events": [{"at": 1.1, "do": "play_sound", "id": &"bell", "pos": Vector3(...)},
              {"at": 1.5, "do": "anim", "actor": "vesper", "clip": "hand_folder"}]}
  ```
  Kamerapfade dürfen Bézierkurven nutzen (`"path": [p0, p1, p2, p3]`).
- **Koop-Sync:**
  - Der Host startet ein Cinematic per RPC an alle Crew-Mitglieder mit `start_at = world.clock.seconds() + 0,35`. Jeder Client spielt lokal ab dem Zeitpunkt.
  - Darstellung der anderen Crew-Mitglieder: Ihre Avatare werden für die Dauer vom Cinematic gesteuert (Positionen aus der Shot-Liste, Slots 1–4).
- **Überspringen:**
  - Erst ab dem **zweiten Ansehen** (pro Profil gespeichert, `user://heist_central_seen.cfg`).
  - Alle Crew-Mitglieder müssen **E halten** (Kreis füllt sich unten rechts im Balken, 1 s).
  - Der Host springt dann zum Ende-Zustand.
- **Depth of Field:** `CameraAttributesPractical` mit `dof_blur_far_enabled` und `dof_blur_near_enabled` für Nahaufnahmen (Werte je Shot).
- **Kamerawackeln:** Perlin-artig (zwei Sinus mit irrationalen Frequenzen), Amplitude in Metern und Grad pro Shot, z. B. Handkamera 0,012 m / 0,25°.
- **Brennweite:** FOV-Werte unten sind vertikale Grad. 70 = weit, 45 = normal, 30 = Tele, 20 = enges Tele.

### 14.2 Animations-Toolkit für Figuren

`crew_model.gd` hat Pivots (`_hips`, `_torso`, `_head`, `_arms[2]`, `_forearms[2]`, `_thighs[2]`, `_shins[2]`) und `_reach_hand(index, target, weight)`. Baue darauf **`heist_central/pose_track.gd`**:

- **Keyframe-Spuren pro Pivot** (Rotation als Euler in Grad, Hüfthöhe, Root-Position, Root-Yaw), Interpolation mit Kurven:
  - `linear`
  - `ease_in_out` (kubisch)
  - `ease_out_back` (Überschwingen 1,7)
  - `hold` (Stufe)
- **Hand-IK-Spur:** Zielpunkt (lokal zu einem Objekt oder zur Welt) und Gewicht 0…1.
- **Blickspur:** Kopfziel in Welt, Gewicht und maximale Drehung (Hals 70° Yaw, 35° Pitch).
- **Clip-Bibliothek** in Daten (`heist_central/clips/*.gd` als `const CLIPS := {...}`).
- **Additive Schichten:**
  - Atmung (Torso-Pitch ±1,2°, 0,25 Hz)
  - Mikro-Bewegung (Kopf ±0,8° Rauschen)
  - Gewichtsverlagerung (Hüfte ±1,5 cm, 0,12 Hz)
  - Diese drei laufen **immer** mit, außer in eingefrorenen Posen.
- **Sekundärbewegung** (Feder-Dämpfer pro Teil, k = 60, d = 9, aktualisiert mit Pivot-Beschleunigung):
  - Mantelschöße (`coat_tails`), Vespers Flügel, Haare (`long_hair`-Locken), Schwanz, Kranichs Kettchen und Monokel, Taschenlampen-Lichtkegel
  - Das hebt die Qualität enorm. **Pflicht in allen Cinematics.**
- **Gesicht:** Augen blinzeln alle 3–6 s (Lid-Blöcke 0,1 s zu), Augenbrauen-Offsets für Stimmungen, Mund offen/zu beim Sprechen (Sprech-Spur: Silben aus der Untertitellänge, 7 Silben/s, Mundblock skaliert Y 0,4–1,0).

### 14.3 Qualitätsregeln (12 Animationsprinzipien, konkret)

1. **Antizipation:** Jede große Bewegung hat eine Gegenbewegung vorher (z. B. vor dem Wurf Arm 0,15 s zurück, Torso 6° Gegenrotation).
2. **Überschwingen und Nachschwingen:** Arme stoppen nicht hart (`ease_out_back`), Mäntel und Haare schwingen nach (Feder).
3. **Bogenbahnen:** Hände bewegen sich in Bögen, nie in geraden Linien (Hand-IK über Bézier mit Mittelpunkt 0,2 m angehoben).
4. **Timing-Kontrast:** schnell rein, langsam halten. Wichtige Posen mindestens 0,35 s halten, damit sie lesbar sind.
5. **Staging:** Silhouette klar, Kamera nie hinter Säulen versteckt. Pro Shot ein Blickfang.
6. **Gewicht:** schwere Objekte (Bohrer, Werk) → Knie beugen (Hüfte −0,12 m), Torso nach hinten lehnen, langsamer.
7. **Kontaktpunkte:** Füße rutschen **nie**. Bei Root-Bewegung Schrittphase an Strecke koppeln (Schrittlänge 0,63 m wie `WALK_STRIDE`).
8. **Schnitt-Regeln:** 180°-Regel einhalten. Schnitte auf Bewegung („Cut on action“). Jeder Shot 1,2–6 s, kein Shot unter 0,8 s außer Schockschnitten.
9. **Kamera:** sanfte Fahrten (`in_out_cubic`), Brennweitenwechsel nur langsam (Dolly-Zoom nur einmal, in C5).
10. **Licht im Cinematic:** pro Cinematic **ein Key-Light** (`SpotLight3D`, nur Layer der Figuren) für Gesichter, damit Gesichter nie im Dunkeln sind (Problem aus der Bar: Spielerfigur war unbeleuchtet. Dort wurde `LIGHT_LAYER` ergänzt; hier gilt dasselbe).
11. **Ton synchron:** jeder Aufprall, Schritt, Klick hat einen Sound auf dem Frame des Kontakts.
12. **Kein Clipping:** Hände nicht durch Objekte, Kamera nicht in Wänden. Prüfe mit Shape-Cast vom Look-Target zur Kamera und schiebe die Kamera bei Kollision nach vorn.

### 14.4 Gemeinsame Clips (müssen existieren)

`idle_breath`, `walk`, `sneak_walk`, `carry_heavy_walk`, `carry_two_hand_idle`, `crouch_in`, `crouch_out`, `point`, `nod`, `shrug`, `hand_over`, `receive`, `turn_look`, `lean_on_wall`, `check_pocket_watch`, `adjust_hat`, `climb_ladder_loop`, `crawl_loop`, `vault_low`, `drop_down`, `land_roll`, `pry_open`, `cutter_squeeze`, `strangle_takedown`, `strangled`, `drag_body`, `kneel_place`, `lever_pull`, `key_turn`, `cower_under_desk`, `fall_dead_forward`, `fall_dead_backward`, `sit_driver`, `sit_passenger_bench`, `slam_door`, `toast_glass`, `bow`.

### 14.5 Kamera-Kleinkram

- **Shake-Profile:** `"handheld"` (0,012 m / 0,25°, 0,9 Hz), `"impact"` (0,08 m / 2°, abklingend 0,4 s), `"engine"` (0,004 m / 0,08°, 18 Hz), `"bell"` (0,03 m / 0,6°, 2,1 Hz, abklingend 2 s).
- **Rack Focus:** DOF-Fokus wandert über 0,6 s vom Vorder- zum Hintergrund.
- **Speed Ramp:** Zeitlupe per eigener Cinematic-Zeit (nicht `Engine.time_scale`, sonst laufen Server-Timer schief). Nur Figuren und Partikel im Shot laufen langsamer.

### 14.6 Interaktive Kurz-Animationen (keine Cutscene, aber hohe Qualität)

| Aktion | Ablauf (Spielerfigur, Third Person sichtbar, First Person Hände) |
|---|---|
| Gitterschneider | Knie runter (0,3 s), Cutter ansetzen, beide Arme drücken rhythmisch (3 Pumpbewegungen à 0,6 s), Funken bei jeder, Gitterstab schnappt mit Klang, Gitter fällt nach dem letzten Stab |
| Würgegriff | Von hinten: Arm um den Hals (Hand-IK auf Gegner-Hals), Gegner zappelt (Arme hoch, Beine strampeln 3×), sinkt in 1,2 s, Spieler legt ihn ab (0,4 s). Gegner nutzt den Clip `strangled` |
| Leiche ziehen | Spieler geht rückwärts, 55 % Tempo, Hände an Schultern, Gegner schleift mit Ragdoll-Füßen |
| Kartenleser | Ausweis aus der Brusttasche ziehen (0,25 s), an den Leser halten, Piep + grüne LED, Tür entriegelt mit Klonk |
| Zahlenschloss | Kamera schwenkt auf das Tastenfeld (UI wie `bank_keypad.gd`) |
| Lastenaufzug | Scherengitter zuziehen (0,7 s, Ziehharmonika-Animation), Hebel, Kabine ruckelt an |

---

## 15. Alle Cinematics Shot für Shot

> Zeitcodes in Sekunden. Positionen lokal zum genannten Bezugsobjekt.
> „Spieler“ = Quest-Besitzer. „Crew 2–4“ = weitere Crew-Mitglieder, falls vorhanden; sonst werden ihre Rollen gestrichen und die Shots bleiben gleich.
> Alle Cinematics: Balken blenden in den ersten 0,32 s ein und in den letzten 0,32 s aus.

---

### C1 – „Ein besonderer Auftrag“ (Bar, 22 s)

**Auslöser:** Option „Ein besonderer Auftrag“ bei Vesper, Vertrauen ≥ 1.
**Bezug:** Bar-Hauptraum (`underground_bar_rooms.gd` → `rooms["A Bar-Hauptraum"]`). Theke bei z −3,38…−2,62, Vesper-Platz `(0,0,-3.62)`. Spieler wird auf `(0,0,-2.12)` gesetzt (wie im Drink-Cinematic `bar_drinks.gd`).
**Musik:** Bar-Musik dimmt auf −14 dB, eine einzelne tiefe Kontrabass-Note setzt ein.

| t | Dauer | Kamera | Handlung | Ton / Untertitel |
|---|---|---|---|---|
| 0,0 | 3,0 | Weit, FOV 50, von `(2.6,1.7,0.4)` langsam nach `(2.2,1.6,-0.2)`, Blick auf die Theke. Kerzenflackern, Grammophon im Vordergrund unscharf (DOF near 0,8 m) | Vesper poliert ein Glas, schaut nicht auf. Spieler steht an der Theke | Gläserklingen leise |
| 3,0 | 3,4 | Nah auf Vesper, FOV 32, `(0.6,1.75,-2.6)` → Blick auf seinen Kopf. Leichte Handkamera | Vesper stellt das Glas ab (Hand-IK), hebt den Blick langsam (Kopf-Pitch −15° → 0° in 0,8 s, ease_out), ein Mundwinkel hoch (Stimmung „smirk“) | **Vesper:** „Du kommst oft genug, um zu wissen, dass ich mehr als Gläser poliere.“ |
| 6,4 | 2,6 | Über die Schulter des Spielers auf Vesper, FOV 40 | Vesper greift unter die Theke (Torso beugt sich 18° nach vorn, Arm verschwindet unter der Kante) | Schublade knarrt |
| 9,0 | 3,2 | **Insert**, FOV 24, von oben auf die Theke, `(0,1.9,-2.9)` Blick senkrecht runter | Die **Lederaktenmappe** wird ins Bild geschoben (Hand mit langen Fingern, Siegelring). Er öffnet die Schnalle (Klick), klappt auf: Blaupause des Zentralamts, Kreidekreis um den Uhrturm | Papierrascheln, **Vesper:** „Das Zentralamt für Statistik.“ |
| 12,2 | 3,4 | Langsame Kranfahrt: Kamera steigt von der Blaupause hoch und kippt (`(0.3,1.5,-2.6)` → `(0.3,2.1,-2.2)`), FOV 30 → 36 | Vesper tippt mit dem Finger auf den Turm, dann auf den Kellerbereich | **Vesper:** „Unter der Uhr liegt ein Ding, das man das Goldene Werk nennt. Es gehört mir. Seit dreihundert Jahren.“ |
| 15,6 | 2,4 | Nah auf das Gesicht des Spielers, FOV 34 | Spieler schaut von der Mappe zu Vesper (Kopf-Yaw 0 → 10°, Blinzeln) | – |
| 18,0 | 2,4 | Zweier-Einstellung von der Seite, FOV 45 | Vesper schiebt die Mappe über die Theke (Bogenbahn), Spieler nimmt sie (`receive`) | **Vesper:** „Ich fahre. Ihr arbeitet. Der Van steht oben.“ |
| 20,4 | 1,6 | Weit von hinten über Vespers Schulter, FOV 50 | Vesper setzt den Zylinder gerade (`adjust_hat`), Balken fahren raus | Bar-Musik kommt zurück |

**Ende:** Item „Vespers Mappe“ im Inventar. Quest `OFFERED`. Wegpunkt zum Bar-Ausgang. HUD-Questbox erscheint mit „Geh zum Van vor der Bar“.

---

### C2 – „Der schwarze Van“ (vor der Bar, 14 s)

**Auslöser:** Quest-Besitzer verlässt die Bar (`county_underground_bar.gd` → `outside`).
**Ort:** Der Van steht 6 m vor dem Bareingang am Straßenrand, Motor läuft (Auspuff-Dampf nachts).

| t | Dauer | Kamera | Handlung | Ton / Untertitel |
|---|---|---|---|---|
| 0,0 | 2,8 | Tief, FOV 28, Straßenniveau 0,3 m, Blick an der Van-Seite entlang. Scheinwerfer blenden (Lens-Flare: 2 weiche Billboard-Scheiben) | Van glänzt im Laternenlicht, Regentropfen-Reflexe auf dem Lack (wenn nachts) | Motor-Leerlauf (tief, 32 Hz Grollen) |
| 2,8 | 2,2 | Nah auf die Fahrertür, FOV 38 | Das Fenster fährt runter (0,9 s). Vespers Gesicht im Halbdunkel, rote Augen leuchten | **Vesper:** „Hinten rein. Und fass nichts an, was tickt.“ |
| 5,0 | 3,6 | Halbtotale von der Straße, FOV 45, Fahrt parallel | Schiebetür gleitet auf (Einrasten mit Klack). Spieler (und Crew) steigt ein: Schritt hoch, Kopf einziehen (Kopf-Pitch 12°), Hand an Türrahmen | Schiebetür-Rollen, Klack |
| 8,6 | 2,0 | Innen, FOV 60, von der Rückwand nach vorn | Spieler setzt sich auf die Bank (`sit_passenger_bench`), Tür schließt von selbst (Vesper drückt einen Knopf) | Tür dumpf, Innenraum still, Uhrticken aus der Mappe |
| 10,6 | 1,8 | Rückspiegel-Insert, FOV 22 | Im Rückspiegel Vespers Augen, er schiebt den Zylinder schräg, weil er ans Dach stößt | **Vesper:** „Verdammte Deckenhöhe.“ |
| 12,4 | 1,6 | Außen weit, FOV 50 | Van fährt los, Rücklichter ziehen rote Streifen (Motion: 3 Nachbild-Quads mit abnehmender Alpha) | Reifen auf Asphalt |

**Ende:** Quest `BOARDING` → bei vollzähliger Crew (Host drückt „Losfahren“ an der Schiebetür, oder 30 s Wartezeit) → `DRIVING`.

---

### C3 – „Der Planungstisch“ (im Van, interaktiv + 2 Mini-Cinematics)

**Teil 1 – Fahrtmontage (12 s, überspringbar sofort, auch beim ersten Mal):**

| t | Dauer | Kamera | Handlung |
|---|---|---|---|
| 0,0 | 3,0 | Hubschrauberblick über der Stadt (300 m Höhe), FOV 40, langsame Fahrt Richtung Nordwest | Van als dunkler Punkt auf der Straße, Laternen ziehen vorbei |
| 3,0 | 3,0 | Am Van entlang, seitlich, FOV 35, Tempo wie Van | Spiegelungen der Laternen gleiten über den Lack |
| 6,0 | 3,0 | Innen, Totale, FOV 62 | Lampe schwingt leicht, Crew wackelt mit den Kurven (Rollwinkel des Vans mitgeben) |
| 9,0 | 3,0 | Insert: Vesper klappt mit einer Hand den Planungstisch aus (Scharniere, Platte rastet ein) | **Vesper:** „Vier Wege rein. Sucht euch einen aus. Ich habe keine Lieblinge.“ |

**Teil 2 – Planung (interaktiv):**
- Kamera senkrecht über der Blaupause (FOV 42), Maus frei, Pins wählen, Karteikarten (Kapitel 7).
- Hover über einen Pin: Er hebt sich 1 cm, Schatten wird weicher, kurzer Kreide-Strich-Sound.
- Abstimmung: Jeder Spieler hat einen farbigen Stecknadelkopf (Spielerfarben). Gewählt ist die Mehrheit.

**Teil 3 – Bestätigung (4 s):**

| t | Dauer | Kamera | Handlung | Ton |
|---|---|---|---|---|
| 0,0 | 1,6 | Insert der Blaupause, FOV 30 | Vespers Hand zieht mit Kreide einen Kreis um den gewählten Pin (Kreidelinie wächst entlang Kreisbahn, 1 s) | Kreidekratzen |
| 1,6 | 2,4 | Vesper im Profil, FOV 36 | Er übergibt das Quest-Item des Wegs an den Spieler (`hand_over`), lehnt sich zurück | **Vesper:** je Weg: A „Lächelt den Pförtner an. Er ist ein Mensch. Fast.“ · B „Der Kanal. Ich hoffe, ihr mögt Ratten.“ · C „Der Scheinwerfer im Nordwesten ist kaputt. Ich hatte damit nichts zu tun. Fast.“ · D „Wer Höhenangst hat, sagt es jetzt.“ · E „Laut. Natürlich. Die Jugend.“ |

Dann Fahrt zum Startpunkt des Wegs (Schwarzblende 0,6 s, Van-Position gesetzt), danach **C4-x**.

---

### C4-A – „Die Lieferung“ (Ladehof-Tor, 20 s)

| t | Dauer | Kamera | Handlung | Ton / Untertitel |
|---|---|---|---|---|
| 0,0 | 3,0 | Außen, Totale über den Zaun, FOV 45, Kamera auf Wachturm-SO-Höhe | Van rollt aufs Tor zu, bremst (Nicken nach vorn 2,5°) | Bremsen, Kies |
| 3,0 | 3,2 | Durch die Windschutzscheibe von innen, FOV 40, Pförtner tritt ans Fenster | Pförtner (Mütze, Zeitung unterm Arm) beugt sich ans Fahrerfenster, Taschenlampe ins Gesicht | **Pförtner:** „Lieferung um diese Zeit?“ |
| 6,2 | 2,6 | Über Pförtners Schulter auf Vesper, FOV 34 | Vesper reicht das Klemmbrett, lächelt (smirk), **seine Hörner sind unter einem Lieferanten-Cap versteckt** (für diesen Weg trägt er eine Mütze statt Zylinder) | **Vesper:** „Lochkarten. Dringend. Sie wissen ja, wie die Statistik ist.“ |
| 8,8 | 3,0 | Nah auf den Pförtner, FOV 28 | Er blättert, Stirnrunzeln (Brauen runter), schaut zum Laderaum, **Schweißperle** am Rand (kleiner Glanzpunkt) | Papierrascheln, Funkknistern |
| 11,8 | 2,4 | **Innen im Laderaum**, dunkel, FOV 55. Licht nur durch Ritzen | Spieler in einer Kiste: Durch die Holzritzen sieht man Streifenlicht über das Gesicht wandern (Lichtstreifen-Quads). Spieler hält den Atem an (Torso still, Atmung aus) | Herzschlag dumpf |
| 14,2 | 2,8 | Außen, FOV 40 | Pförtner stempelt das Formular (Stempel hoch, Schlag, Hand fängt den Rückstoß). Er winkt. Das Tor gleitet auf | Stempel-Klack, Tormotor |
| 17,0 | 3,0 | Hoch, FOV 50, über dem Ladehof | Van setzt rückwärts an die Rampe (Rückfahrwarner piept), Hecktüren gehen auf. Kistendeckel heben sich einen Spalt | Piepen, Holzknarren |

**Ende:** Spieler stehen in Kisten am Rampenrand, Kontrolle zurück. Pförtner geht zurück in sein Häuschen (Verdacht 20 s, siehe 7.1).

---

### C4-B – „Der Kanal“ (Gully Nordgarten, 12 s)

| t | Dauer | Kamera | Handlung | Ton |
|---|---|---|---|---|
| 0,0 | 2,6 | Im Schacht, von unten nach oben, FOV 70, Taschenlampe als einziges Licht | Spieler klettert die Leiter hoch (`climb_ladder_loop`, 3 Sprossen), Wassertropfen fallen von oben ins Licht (Partikel) | Tropfen, Echo |
| 2,6 | 2,4 | Nah auf die Hände am Gullydeckel, FOV 35 | Schultern gegen den Deckel, zwei Stöße (Antizipation: in die Knie, dann hoch). Beim zweiten hebt er sich | Eisenkratzen |
| 5,0 | 3,2 | **Außen, Bodenniveau, FOV 30**, durch Heckenblätter (unscharfer Vordergrund) | Der Deckel schiebt sich zur Seite, Kopf des Spielers schaut raus, sieht sich um (Kopf-Yaw −40 → +40 in 1,4 s, Pause in der Mitte). Im Hintergrund unscharf eine Wache, die vorbeigeht | Grillen, ferne Schritte |
| 8,2 | 2,0 | Kamera folgt einer Wache, FOV 40, Rack Focus auf sie | Wache biegt um die Hecke, ohne zu schauen | Schritte auf Kies |
| 10,2 | 1,8 | Weit, FOV 55 | Spieler zieht sich raus, rollt hinter die Hecke (`land_roll`) | Kies, Laub |

---

### C4-C – „Der blinde Fleck“ (Zaunfeld 7 und Westfassade, 10 s)

Spielt **nach** dem interaktiven Zaunschnitt, wenn der erste Spieler das Loch passiert.

| t | Dauer | Kamera | Handlung | Ton |
|---|---|---|---|---|
| 0,0 | 2,4 | Vom kaputten Scheinwerfer runter, FOV 45. Der Scheinwerfer flackert, Bild wird im Takt dunkel | Spieler zwängt sich durchs Loch, Jacke bleibt kurz hängen (Stoffzipfel spannt, reißt los) | Summen, Klick, Stoffriss |
| 2,4 | 2,6 | Seitlich am Zaunstreifen, FOV 35 | Streifenwache kommt mit Taschenlampe, Spieler presst sich flach an den Innenzaun (`lean_on_wall`), der Lichtkegel streift seine Stiefelspitze | Herzschlag |
| 5,0 | 2,6 | Unten an der Fassade, FOV 60, nach oben | Steckleiter wird angelegt (3 Segmente rasten ein, Klack-Klack-Klack), Spieler klettert | Metallklacken |
| 7,6 | 2,4 | Innen aus der Westgalerie, FOV 40, Fenster im Bild | Das Fenster wird von außen aufgehebelt (`pry_open`), Spieler gleitet über die Brüstung (`vault_low`) | Holzknarren |

---

### C4-D – „Die Seilrutsche“ (Hügel NO → Uhrturm, 16 s)

| t | Dauer | Kamera | Handlung | Ton |
|---|---|---|---|---|
| 0,0 | 2,8 | Hinter dem Spieler auf dem Hügel, FOV 50, Turm in der Bildmitte, Mond dahinter | Spieler legt den Enterhakenwerfer an (`aim`), atmet aus | Wind |
| 2,8 | 1,6 | **Schuss**, Kamera folgt dem Haken (Kamera fliegt hinter dem Haken her, FOV 70, Speed Ramp 1,0 → 0,4 → 1,0) | Haken dreht sich, Seil entrollt sich als Kettenlinie | Zischen, Seilsurren |
| 4,4 | 1,4 | Nah am Turmgesims, FOV 30 | Haken schlägt ein, die drei Zacken krallen sich, Steinsplitter (Partikel) | Metallischer Schlag, kurzer Shake „impact“ |
| 5,8 | 2,0 | Zurück am Hügel, FOV 40 | Seil spannt sich (Durchhang verringert sich in 0,5 s), Spieler hakt die Rolle ein | Spannen, Klick |
| 7,8 | 4,2 | **Rutschfahrt**, Kamera erst vor dem Spieler rückwärts mitfliegend (FOV 55), dann seitlich (FOV 40), das Gelände zieht unten vorbei, Suchscheinwerfer kreuzen knapp unter ihm | Spieler hängt mit beiden Armen, Beine angezogen, Körper schwingt nach (Feder) | Rollensurren steigt an, Wind laut |
| 12,0 | 2,4 | Am Turmdach, FOV 35 | Spieler lässt los, landet (`land_roll`), Rolle schlittert weiter | Aufprall dumpf |
| 14,4 | 1,6 | Blick durch die Dachluke nach unten, FOV 45 | Unten zwischen Zahnrädern: ein Sessel, darin eine dunkle Gestalt mit Monokel-Glanz | Tiefes Räderwerk-Mahlen, ein Pendelschlag |

Weitere Crew-Mitglieder: 3-s-Kurzfassung (nur Shots ab 7,8 s komprimiert).

---

### C4-E – „Glockenschlag“ (Haupttor, 9 s)

| t | Dauer | Kamera | Handlung | Ton / Untertitel |
|---|---|---|---|---|
| 0,0 | 2,0 | Nah auf die Ladung am Torschloss, FOV 28 | Zeitzünder-Zifferblatt tickt von 3 runter | **Vesper (Funk):** „Drei.“ |
| 2,0 | 1,4 | Pförtnerhaus, FOV 40 | Pförtner schaut von der Zeitung auf, Brauen hoch | **Vesper:** „Zwei.“ |
| 3,4 | 1,2 | Weit, FOV 55, Crew hinter dem Van in Deckung | Hände über Ohren (`crouch_in`) | **Vesper:** „Glocke.“ |
| 4,6 | 2,4 | Explosion in **Zeitlupe** (Cinematic-Zeit 0,25 für 1,2 s, dann 1,0), FOV 50 | Torflügel klappen auf, Funken, Rauchring, Glockenton (der Sprengkörper klingt wie eine Glocke) | Glockenton + Explosion, Shake „bell“ |
| 7,0 | 2,0 | Hinter der Crew, FOV 45 | Rote Rundumleuchten gehen an, Sirene. Crew stürmt los | Sirene |

---

### C5 – „Hüter der gezählten Stunden“ (Boss-Intro, 24 s)

**Variante Turm** (Standard). Arena-Mitte = Pendelachse.

| t | Dauer | Kamera | Handlung | Ton / Untertitel |
|---|---|---|---|---|
| 0,0 | 3,2 | Vom Eingang, FOV 55, langsame Fahrt vorwärts zwischen zwei riesigen Zahnrädern (sie füllen links und rechts das Bild) | Spieler betritt die Kammer. Gegenlicht der Zifferblätter, Staub in Lichtstrahlen | Räderwerk-Mahlen laut, Ticken |
| 3,2 | 2,8 | Nah auf den Sessel von hinten, FOV 32 | Eine Hand (Messing, mechanisch) auf der Armlehne, die Finger tippen im Takt der Uhr | Fingertippen synchron mit Ticken |
| 6,0 | 2,6 | Seitlich auf Kranichs Gesicht, FOV 28, Rack Focus vom Monokel aufs Auge | Auge öffnet sich (Lid hoch in 0,4 s), Monokel blitzt | Einzelner hoher Glockenton |
| 8,6 | 3,4 | **Dolly-Zoom** (Vertigo-Effekt): Kamera fährt 2 m zurück, FOV 28 → 48, Fokus auf Kranich | Er erhebt sich langsam aus dem Sessel (Antizipation: Gewicht nach vorn, dann hoch), Gehrock entfaltet sich (Feder), Rücken-Uhrwerk dreht hoch, Dampfstoß | **Kranich:** „Neunzehn Minuten zu spät. Ich habe es notiert.“ |
| 12,0 | 3,0 | Über Kranichs Schulter auf die Crew, FOV 40 | Er zieht die Taschenuhr, klappt sie auf | **Kranich:** „Jede Sekunde in dieser Stadt wird gezählt. Eure sind gleich vorbei.“ |
| 15,0 | 2,4 | Unten im Räderwerk, Untersicht, FOV 60 | Er greift den Stockdegen aus der Sesselseite, wirbelt ihn einmal ums Handgelenk (360° in 0,5 s, `ease_out_back`) | Metallisches Schwirren |
| 17,4 | 2,6 | Nah auf das Pendel, FOV 35 | Pendel schwingt durchs Bild, dahinter erscheint seine Silhouette | Pendel-Wusch |
| 20,0 | 2,6 | Weit von oben, FOV 60, gesamte Arena | Kranich nimmt Kampfhaltung an, Flinte in der Mechanikhand | **Name und Titel blenden groß in der Bildmitte ein** (Serif 44 px / 18 px, 0,6 s ein, 1,4 s halten, 0,6 s aus), dann wächst die **Boss-Lebensleiste** von der Mitte nach außen |
| 22,6 | 1,4 | Balken raus | – | Boss-Musik setzt mit dem ersten Schlag ein |

**Variante Gewölbe** (Maulwurf 50 %, 18 s):
- Lastenaufzug kommt herunter, Scherengitter öffnet sich von allein, Kranich steht in der Kabine.
- Gleiche Text-Zeilen, ohne Dolly-Zoom. Stattdessen langsamer Push-in auf ihn, während Funken des Bohrers durchs Bild fliegen.

**C5b – Phase 2 (4 s):**
1. Kranich zieht an einem Hebel (FOV 36).
2. Schnitt auf die Glocke (FOV 30, Untersicht). Sie schwingt, und der Ton schickt eine Staubwelle durch den Raum.
3. Schnitt zurück: Sein Degen klappt zur Kettenpeitsche auf (Glieder fallen nacheinander aus dem Stock).
- **Kranich:** „Die Stunde schlägt.“

**C5c – Phase 3 (3 s):**
1. Nah auf ein Zifferblatt von innen. Die Zeiger stoppen, zittern und rasen rückwärts.
2. Licht wird rot.
3. **Kranich (leise):** „Dann eben rückwärts.“

---

### C6 – Bohrer-Start (In-Engine-Moment, 3 s, Spieler behalten danach sofort Kontrolle)

| t | Dauer | Kamera | Handlung |
|---|---|---|---|
| 0,0 | 1,2 | Seitlich, FOV 40, auf Hebelhöhe | Hand legt den Hebel um (Antizipation: Hand 5 cm hoch, dann runter), Display springt von „BEREIT“ auf „0 %“ |
| 1,2 | 1,8 | Fahrt am Bohrer entlang zur Krone, FOV 35 → 30 | Motor heult hoch (Pitch 0,6 → 1,0), Lüfter läuft an, erste Funken spritzen an der Tür, Shake „engine“ |

---

### C7 – „Die Kranich-Tür“ (Tresoröffnung, 18 s)

| t | Dauer | Kamera | Handlung | Ton / Untertitel |
|---|---|---|---|---|
| 0,0 | 2,2 | Nah auf das Zeitschloss, FOV 26 | Der Chronometer-Schlüssel steckt, Spieler dreht ihn (`key_turn`, 90° in 0,6 s). Die Zeiger auf dem Zeitschloss beginnen zu laufen | Klick, Federsurren |
| 2,2 | 3,0 | Die Welle an der Wand hoch, Kamera folgt (Tilt nach oben, FOV 40) | Ein Ruck geht durch die Welle, Staub rieselt aus den Fugen | Tiefes Mahlen von oben (Turm) |
| 5,2 | 2,0 | **Schnitt hoch zum Uhrturm von außen**, FOV 45 | Alle vier Zifferblätter springen gleichzeitig auf 12:00. Die Glocke schlägt einmal | Glockenschlag (Fernhall) |
| 7,2 | 3,2 | Zurück, Totale auf die Tür, FOV 38 | Die **12 Riegelbolzen** fahren nacheinander ein (je 0,18 s Abstand, im Uhrzeigersinn), jeder mit eigenem Klonk | 12× Klonk, steigende Tonhöhe |
| 10,4 | 3,6 | Langsame Fahrt seitlich, FOV 35 | Die Tür schwenkt auf (sehr schwer: erst 0,5 s gar nichts, dann langsam anlaufend, 90° in 3 s, am Ende sanft abgebremst). **Goldenes Licht** fällt aus dem Spalt auf die Gesichter der Crew (Key-Light warm, Volumen-Lichtkegel) | Hydraulikzischen, tiefes Schwingen |
| 14,0 | 2,4 | Durch die Tür hinein, FOV 50, langsamer Push | Das Goldene Werk unter der Glasglocke, die Ringe drehen sich, Licht pulsiert | Glockenhelles Summen |
| 16,4 | 1,6 | Nah auf ein Crew-Gesicht im Goldlicht, FOV 30 | Augen weiten sich (Lid-Blöcke höher), Mund leicht offen | **Vesper (Funk):** „Da ist es. Mit beiden Händen.“ |

---

### C8 – „Die letzte Sekunde“ (Boss-Tod, 14 s)

| t | Dauer | Kamera | Handlung | Ton / Untertitel |
|---|---|---|---|---|
| 0,0 | 1,6 | **Zeitlupe** (0,2), FOV 40, auf Kranich beim letzten Treffer | Treffer-Funken am Rücken-Uhrwerk, Zahnrad springt heraus und rollt weg | Gedehnter Treffer-Sound |
| 1,6 | 2,6 | Normale Zeit, FOV 35 | Er taumelt zwei Schritte rückwärts (`fall_dead_backward` Anfang), stützt sich mit der Messinghand an einem Zahnrad ab | Schweres Atmen |
| 4,2 | 2,4 | Nah auf das Gesicht, FOV 26 | Monokel fällt aus dem Auge, pendelt an der Kette (Feder) | **Kranich:** „Neunzehn Minuten …“ |
| 6,6 | 2,2 | Auf die Taschenuhr in seiner Hand, FOV 22 | Er klappt sie auf: der Zeiger bleibt stehen | Ticken hört auf |
| 8,8 | 2,6 | Weit, FOV 50 | Er sinkt auf die Knie, dann zur Seite. Ragdoll übernimmt ab Kontakt mit dem Boden. Das Rücken-Uhrwerk stößt einen letzten Dampfstoß aus | Aufprall, Zischen |
| 11,4 | 2,6 | Langsame Kranfahrt nach oben, FOV 45 | Das gesamte Räderwerk läuft langsamer aus und bleibt stehen. Stille. Der Chronometer-Schlüssel rutscht aus seiner Westentasche und beginnt zu leuchten | Stille, dann ein heller Ton |

Danach: Lebensleiste blendet aus, Schlüssel ist aufhebbar. Musik zurück auf Alarm-Musik oder Stille, je nach Alarmstufe.

---

### C9 – „Abfahrt mit Stil“ (Flucht, 22 s)

**Auslöser:** Erfolgsbedingung aus 13.1. Variante je Treffpunkt; hier die Ladehof-Variante (A/D). Die anderen passen nur die Kulisse an.

| t | Dauer | Kamera | Handlung | Ton / Untertitel |
|---|---|---|---|---|
| 0,0 | 2,4 | Innen im Van, FOV 60 | Das Goldene Werk steht auf dem Samtsockel, sein Licht füllt den Laderaum warm. Letzter Spieler springt rein, Schiebetür knallt zu | Tür-Knall |
| 2,4 | 1,8 | Fahrerplatz, FOV 34 | Vesper legt die Taschenuhr weg, greift den Schalthebel | **Vesper:** „Haltet euch fest. Und das Werk auch.“ |
| 4,2 | 2,4 | Außen, tief, FOV 30, vor dem geschlossenen Ladehof-Tor | Van beschleunigt frontal auf die Kamera zu | Motor brüllt |
| 6,6 | 1,8 | **Zeitlupe** (0,3), FOV 45, seitlich | Van durchbricht das Tor. Torteile fliegen (8 RigidBody-Trümmer mit Drehung), Funken | Krachen gedehnt, Shake „impact“ |
| 8,4 | 2,6 | Hubschrauberblick, FOV 50 | Van rast die Zufahrt runter, Suchscheinwerfer folgen, aus dem Haupttor kommen Wachen gerannt, Schüsse als Tracer (`shot_tracer.gd`) | Schüsse, Sirene |
| 11,0 | 2,4 | Innen, Handkamera stark, FOV 62 | Crew duckt sich, Kugeln schlagen durch die Seitenwand (Lichtpunkte entstehen als Einschusslöcher, `bullet_hole.gdshader`) | Einschläge |
| 13,4 | 2,6 | Außen, Fahrt parallel, FOV 38 | Zwei Streifenwagen kommen von vorn an der Autobahn-Auffahrt. Vesper zieht einen Hebel am Armaturenbrett: Aus dem Heck fallen **Krähenfüße** (kleine Würfel-Partikel) | **Vesper:** „Manieren, sagte ich.“ |
| 16,0 | 2,4 | Hinter dem Van, FOV 45 | Erster Streifenwagen platzt die Reifen, dreht sich quer, der zweite fährt ihm hinten rein | Reifenquietschen, Crash |
| 18,4 | 2,6 | Weit, Hubschrauber steigt, FOV 50 → 40 | Van verschwindet in der Stadt Richtung Bar, die Lichter der Stadt ziehen auf | Sirenen leiser werdend, Flucht-Musik endet mit einem Akkord |
| 21,0 | 1,0 | Schwarzblende | – | – |

---

### C10 – „Zurück im Keller“ (Underground Bar, 26 s)

**Ort:** Bar-Hauptraum. Die Bar ist für die Szene leer, bis auf die heutigen Händlerinnen (Rotation), die an ihren Plätzen applaudieren oder ihrem Charakter entsprechend reagieren.

| t | Dauer | Kamera | Handlung | Ton / Untertitel |
|---|---|---|---|---|
| 0,0 | 3,0 | Treppe runter, FOV 55, hinter der Crew | Crew kommt die Bartreppe runter, der Träger mit dem Werk zuerst (es erleuchtet das Treppenhaus golden) | Schritte auf Holz, Grammophon |
| 3,0 | 2,6 | Nah, Händlerinnen-Reaktionen, je 0,9 s | z. B. Mila pfeift, Ronja verschränkt anerkennend die Arme, Valerie hebt ihr Glas, Rosalie klatscht (bei Darling hüpft sie) | Pfiff, Klatschen |
| 5,6 | 3,4 | Hinter der Theke über Vespers Schulter, FOV 40 | Träger stellt das Werk auf die Theke. Vesper legt beide Hände an die Glasglocke | – |
| 9,0 | 3,6 | Nah auf Vesper, FOV 30, Licht des Werks von unten auf seinem Gesicht | Er nimmt den Zylinder ab, legt ihn auf die Theke. **Erstes Mal, dass man ihn ohne Hut sieht.** Hörner ganz sichtbar. Er schaut lange auf das Werk | **Vesper:** „Dreihundert Jahre. Und es läuft noch.“ |
| 12,6 | 3,0 | Insert auf das Werk, FOV 24 | Die Ringe drehen sich, im Kern sieht man kurz ein winziges Zifferblatt | Summen wird zu einer leisen Melodie (3 Töne) |
| 15,6 | 3,4 | Zweier mit Vesper und Spieler, FOV 42 | Vesper schiebt dem Spieler den Zylinder zu (`hand_over`) | **Vesper:** „Der alte. Ich habe einen neuen. Trag ihn mit Würde, oder gar nicht.“ |
| 19,0 | 3,0 | Weit, FOV 55 | Vesper schenkt allen ein Glas Höllenkirsch ein (Gläser gleiten über die Theke wie im Drink-Cinematic), alle heben die Gläser (`toast_glass`) | **Vesper:** „Auf die Zeit. Sie gehört jetzt wieder uns.“ |
| 22,0 | 2,6 | Kranfahrt rückwärts aus der Bar, FOV 50 → 60 | Lichter, Musik, das Werk glänzt auf der Theke | Bar-Musik voll |
| 24,6 | 1,4 | Balken raus | Belohnung wird angezeigt (Panel: Lohn, Beute, Zuneigung +120, Item) | – |

**Ende:** Quest `COMPLETE`. Das Goldene Werk bleibt **dauerhaft als Deko auf Vespers Theke** stehen (ab jetzt in der Bar sichtbar, nicht stehlbar).

---

## 16. Multiplayer, Speichern, Fehlerfälle

### 16.1 Synchronisation

- **Host-State:**
  - `quest_state`, `route`, `crew` (Peer-IDs), `alarm`, `boss_hp`, `boss_phase`
  - `drill_progress`, `drill_fault`, `drill_parts`
  - `key_holder`, `work_holder`, `opened_doors`, `disabled_cameras`, `dead_guards` (IDs)
  - `cinematic` (ID, Startzeit)
- Verteilt per `_publish()` an die Crew, nur bei Änderungen, sonst 4 Hz für HP und Bohrfortschritt.
- **Spät beitretende Spieler** (`coop._roster_ready` → `heist.sync_peer(peer)`): Sie sind **nicht** Crew. Sie sehen das Gelände im aktuellen Zustand (offene Tore, kaputte Fenster), aber keine Questbox und keine Cinematics.
- **Wachen und Boss** laufen nur auf dem Host. Clients bekommen Transforms und Animationszustände wie bei `city_resident`.

### 16.2 Speichern

- Die Mission wird **nicht mitten drin** gespeichert. Verlässt der Host das Spiel, wird die Quest auf `OFFERED` zurückgesetzt (Mappe bleibt, Fortschritt weg).
- Gespeichert pro Profil (`user://heist_central.cfg`): `completed_count`, `last_completed_day`, `cinematics_seen`.

### 16.3 Fehlschlag

- Alle Crew-Mitglieder gleichzeitig kampfunfähig: **Schwarzblende**, Vesper-Funk: „Das war nichts. Ich hole euch raus. Diesmal.“ Die Crew erwacht in der Bar, Quest `FAILED` → zurück auf `OFFERED`, neuer Versuch erst am nächsten Spieltag.
- Das Goldene Werk wird zerstört? **Kann nicht passieren**, es ist unzerstörbar. Fällt es bei einem gefallenen Träger zu Boden, kann es ein anderer aufheben.
- Der Van wird nicht beschädigt, Vesper ist unverwundbar (er ist der Fahrer).

---

## 17. Dateistruktur und Meilensteine

### 17.1 Dateien

```
heist_central/
  heist_central.gd        # Manager-Node "HeistCentral": Setup, Streaming, Zustände, RPCs
  heist_quest.gd          # Quest-Zustandsmaschine, Ziele, HUD-Questbox
  central_layout.gd       # const-Daten: Räume, Wachen-Routen, Kameras, Laser, Türen, Items
  central_building.gd     # baut Hülle, Turm, Etagen, Treppen (nutzt central_props)
  central_props.gd        # alle Prop-Builder aus 3.8
  central_tower.gd        # Uhrwerk: Räder, Pendel, Zifferblätter, Glocke (animiert)
  central_fence.gd        # Zaun, Tore, Wachtürme, Scheinwerfer
  central_security.gd     # Alarmstufen, Kameras, Laser, Platten, Wachen-KI (eigene, schlanke)
  central_guard.gd        # Amtswache (erbt/nutzt city_resident)
  central_boss.gd         # Kranich: Werte, Phasen, Attacken, Telegraphs
  boss_bar.gd             # UI Lebensleiste
  drill_mole.gd           # Maulwurf: Teile, Aufbau, Fortschritt, Störungen
  vault_door.gd           # Tresortür, Riegel, Zeitschloss
  golden_work.gd          # Zielobjekt + Trage-Logik
  vesper_van.gd           # Van-Modell, Türen, Spline-Fahrt, Fahrer
  planning_table.gd       # Planungstisch-UI
  central_items.gd        # Modelle Quest-Items
  heist_cinematic.gd      # Shot-Player, Balken, Untertitel, Skip, Sync
  pose_track.gd           # Keyframe-Spuren, Hand-IK, Blick, Sekundärbewegung
  cinematics/
    c01_offer.gd … c10_debrief.gd    # Shot-Listen als const-Daten
  clips/
    common_clips.gd, boss_clips.gd, vesper_clips.gd
documentation/HEIST_UHRWERK.md      # Kurzbeschreibung + Abweichungen
tests/
  heist_central_regression.gd
  heist_central_coop.gd
  heist_central_cinematics.gd
  render_heist_central.gd
```

**Eingriffe in bestehende Dateien** (klein halten):
- `coop.gd`: Laden, falls vorhanden; `reset_session`, `sync_peer`; Panel-Handling für Planungstisch.
- `county_landscape.gd`, `county_city.gd`, `county_roads.gd`: Abflachung, Bäume, Lots, Zufahrt.
- `county_map.gd`, `county_map_pin.gd`: POI „Zentralamt“ mit Pin (stilisierte Uhr), sichtbar immer. Missions-Wegpunkte nur für die Crew.
- `bar_cast/bar_cast.gd`: Option „Ein besonderer Auftrag“ bei Vesper, Text Stufe 1.
- `bar_cast/cast_affection.gd`: `GAIN["heist"] = 120`.
- `player_gear.gd`: Interaktions-Präfix `heist_*` an `world.heist` weiterreichen; Trage-Zustand (keine Waffen).
- `hud.gd`: Questbox und Boss-Leiste einhängen.
- `cheat_chat.gd`: `/heist …` (siehe 18).

### 17.2 Meilensteine (in dieser Reihenfolge, jeder einzeln testbar)

1. **M1 Gelände:** Abflachung, Zufahrt, Zaun, Tore, Türme, Außenanlage. Render-Test aus 4 Richtungen + Kartenscreenshot.
2. **M2 Gebäude:** Hülle, Turm mit echter Uhrzeit, alle Etagen, Treppen begehbar, Props. Render-Tests: Halle von Südwest (Konzeptbild-Perspektive!), Galerie, Direktion, Uhrwerk, Gewölbe.
3. **M3 Quest-Grundgerüst:** Vesper-Option, Mappe, Zustandsmaschine, HUD-Box, Van fährt (ohne Cinematics).
4. **M4 Einstiegswege A–E** spielbar (Mechanik ohne Cinematics).
5. **M5 Sicherheit:** Wachen, Kameras, Laser, Platten, Alarmstufen, Lockdown.
6. **M6 Maulwurf und Tresor.**
7. **M7 Boss** mit Phasen und Lebensleiste.
8. **M8 Flucht** und Abschluss (Belohnung, Deko in der Bar).
9. **M9 Cinematic-System** (`heist_cinematic.gd`, `pose_track.gd`) mit Testszene.
10. **M10 Alle Cinematics** C1–C10 laut Abschnitt 15.
11. **M11 Politur:** Ton, Musikzustände, Partikel, Licht, Performance.
12. **M12 Koop-Test** mit 2 Instanzen (Host + Gast) über den ganzen Ablauf.

---

## 18. Debug-Befehle und Tests

### 18.1 Cheat-Chat (`cheat_chat.gd`)

| Befehl | Wirkung |
|---|---|
| `/heist go` | Teleport vors Haupttor |
| `/heist inside` | Teleport in die Halle |
| `/heist unlock` | Vesper-Vertrauen lokal auf Stufe 1 setzen |
| `/heist start [a\|b\|c\|d\|e]` | Quest direkt mit Weg starten (überspringt C1–C3) |
| `/heist stage <state>` | Zustand setzen (z. B. `boss`, `drilling`, `escape`) |
| `/heist alarm <0-3>` | Alarmstufe setzen |
| `/heist boss [hp%]` | Boss-Intro auslösen bzw. HP setzen |
| `/heist drill <0-100>` | Bohrfortschritt setzen |
| `/heist cine <c1…c10>` | Cinematic abspielen (zum Prüfen) |
| `/heist reset` | Mission komplett zurücksetzen |

### 18.2 Tests (headless, Muster wie `tests/bar_cast_regression.gd`)

**Wichtig aus Erfahrung:** Auf langsamen Testrechnern laufen nur ~4 FPS. **Nie feste Frame-Zahlen abwarten**, immer auf Zustände warten (mit Zeit-Timeout über `Time.get_ticks_msec()`). Sonst brechen Tests mit freigegebenen Nodes ab und hängen, weil Godot bei Skriptfehlern nicht beendet.

- `heist_central_regression.gd`:
  - Gelände kollidiert nicht mit Stadt, Straße oder Bahn.
  - Zaun ist geschlossen: Raycast-Ring um das Gelände, kein Durchlass außer an den definierten Schwachstellen.
  - Alle Treppen sind begehbar: CharacterBody läuft von EG bis Turm.
  - Quest nicht annehmbar unter Stufe 1, annehmbar ab Stufe 1.
  - Jeder Weg A–E führt in `INFILTRATION` bzw. `LOUD`.
  - Bohrer-Aufbau mit 3 Teilen, Störungen sind behebbar.
  - Tresor öffnet nur mit Bohrer **und** Schlüssel.
  - Boss: Phasenwechsel bei 66 % / 33 %, Tod droppt Schlüssel.
  - Flucht: Erfolg nur mit Werk im Van **und** Boss tot.
  - Belohnung und Zuneigung +120.
- `heist_central_coop.gd`: Host + Gast, Gast stimmt am Planungstisch ab, Gast trägt das Werk, Boss-HP synchron, Cinematic-Start auf beiden innerhalb von 0,1 s.
- `heist_central_cinematics.gd`:
  - Jedes Cinematic startet, Balken oben und unten gleich hoch, Untertitel im unteren Balken.
  - Kamera kehrt am Ende zur Spielerkamera zurück, Eingabe wieder an, HUD wieder sichtbar.
  - Kamera nie in Geometrie: Shape-Cast-Prüfung pro 0,1 s.
- `render_heist_central.gd`: Screenshots (1280×720, `xvfb-run`, `--rendering-driver opengl3`) von:
  - Halle aus Konzeptbild-Perspektive (erhöht von Südwest, Blick schräg nach unten)
  - Uhrwerk
  - Tresortür
  - Maulwurf in Betrieb
  - Boss mit Lebensleiste
  - je 1 Standbild aus jedem Cinematic (bei 50 % Laufzeit)

---

## 19. Abnahme-Checkliste

- [ ] Ort entspricht Dominiks Markierung (NW-Stadtrand), Zufahrt vom Autobahnknick `(-760,-350)`.
- [ ] Doppelter Gitterzaun mit Stacheldraht, Türmen und Scheinwerfern umrahmt das ganze Gelände.
- [ ] Das Gebäude erinnert auf den ersten Blick ans Konzeptbild: offene Halle, Holzgalerien, rote Säulen, Teppich, Schreibtischreihen, geschwungene Theke mit Archivwand, Uhrturm mit Zickzacktreppe und Räderwerk.
- [ ] **Kein** prozeduraler Raumgenerator in diesem Gebäude.
- [ ] Quest nur ab Vertrauen 1 bei Vesper, nur für die Crew aktiv.
- [ ] Vesper fährt den schwarzen Van, wartet am Treffpunkt, kommentiert per Funk.
- [ ] 4 Schleich-Wege + 1 lauter Weg, jeder mit eigenem Cinematic.
- [ ] Sicherheit (Wachen, Kameras, Laser, Platten, Türen) vollständig handplatziert.
- [ ] Riesenbohrer „Maulwurf“ in 3 Teilen, Aufbau, Störungen, Verteidigung.
- [ ] Boss mit Intro, 3 Phasen, Telegraphs, Lebensleiste oben, Tod-Cinematic. Muss sterben.
- [ ] Quest-Items existieren nur in dieser Mission.
- [ ] Flucht-Cinematic, Ende in der Underground Bar, Goldenes Werk bleibt als Deko.
- [ ] Alle Cinematics: Balken oben und unten im Stil der bestehenden, Untertitel im unteren Balken, Sekundärbewegung, Gesichtsanimation, Key-Light, kein Clipping, Koop-synchron, Skip erst ab dem zweiten Ansehen.
- [ ] Alle Texte Deutsch.
- [ ] Ohne `bar_cast/` und `heist_central/` startet das Spiel fehlerfrei.
- [ ] Alle Tests grün, mindestens 60 FPS in der Halle im Alarm.
- [ ] `documentation/HEIST_UHRWERK.md` beschreibt Bedienung, Debugbefehle und Abweichungen von diesem Guide.
