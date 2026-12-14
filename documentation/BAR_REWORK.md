# Underground Bar – Umsetzungsbericht

Der Bar-Zugang liegt im fest benannten Haus `house_0_004`. Die normale Haustür bleibt der Zugang ins Haus. Die separate Holztür an der Rückwand des leeren Erdgeschosses startet die Sequenz. Nach dem Ausstieg steht der Spieler von innen vor dieser Tür.

## Dateien

| Typ | Dateien |
|---|---|
| Neu | `underground_bar_config.gd`, `underground_bar_rooms.gd`, `underground_bar_surface.gdshader` |
| Ersetzt | `county_underground_bar.gd` |
| Angepasst | `county_building.gd`, `county_city.gd`, `county_crime.gd`, `coop.gd`, `player.gd`, `player_gear.gd`, `cheat_chat.gd`, `field_audio.gd` |
| Neu, Audio | `assets/audio/bar_creak.wav`, `bar_clink.wav`, `bar_gramophone.wav`, `bar_room_tone.wav` und die zugehörigen `.wav.import`-Dateien |
| Neu, Tests | `tests/bar_rework_regression.gd`, `tests/bar_rework_coop.gd` |
| Neu, Bericht | `documentation/BAR_REWORK.md` |

Das bisherige Bar-Skript wurde am vorhandenen Dateipfad ersetzt. Die alte Außentür-Interaktion, die geraden Stufen und der alte Barraum sind entfernt. Vorhandene Änderungen außerhalb des Reworks bleiben im Arbeitsstand.

## Anforderungen

R8–R19 sind im Guide ohne eigene Kennzeichnung beschrieben. Die Tabelle ordnet diesen Nummern die Anforderungen aus den Kapiteln 4–6 und 8 zu.

| ID | Datei und Stelle | Prüfung |
|---|---|---|
| R1 | `underground_bar_config.gd` · `HOUSE_ID` | Ja, feste ID im laufenden Spiel |
| R2 | `county_building.gd` · `clear_bar_house`, `_build_ground_room`, `_load_upper_room`; bestehender Bewohnerausschluss in `county_population.gd` | Ja, Raum ohne Einrichtung oder Beute, kein Bewohner- oder Garagenfahrzeug-Datensatz |
| R3 | `county_underground_bar.gd` · `build`; `player_gear.gd` · `_interact` | Ja, eigener E-Zugang innen |
| R3a | `county_underground_bar.gd` · `outside`, `_build_phases`, `_finish` | Ja, Haustür weiterhin normale Interaktion und Ausstieg im Haus |
| R4 | `county_underground_bar.gd` · `build` | Ja, der neue Türrahmen liegt vollständig im Haus |
| R5 | `underground_bar_config.gd` · `CELL`; `underground_bar_rooms.gd` · `build` | Ja, unabhängige Innenraum-Zelle und eigene Lichtquellen |
| R6 | `underground_bar_rooms.gd` · `_outer_shell`; `county_underground_bar.gd` · `contains` | Ja, 1.440 Sichtstrahlen aus Räumen und Schacht blieben innerhalb der Hülle |
| R7 | `county_underground_bar.gd` · `_update_view`; `player.gd` · `_move_local`; `coop.gd` · `_local_in_bar` | Ja, eigene Kameraumgebung, keine Außenkarte im Barbereich, kein Rücksetzen beim Laufen |
| R8 | `county_underground_bar.gd` · `_build_phases`, `tick_player` | Ja, fünf vollständige Eingänge |
| R9 | `county_underground_bar.gd` · `_build_phases`, `_finish` | Ja, fünf vollständige Ausgänge ins Haus |
| R10 | `county_underground_bar.gd` · `use`, `_pose`, `_finish` | Ja, Ego während der Sequenz und vorherige Third-Person-Perspektive danach |
| R11 | `county_underground_bar.gd` · `abort`, `_finish`, `cancel_session` | Ja, kontrollierter Abbruch mit Wiederherstellung von Eingabe, HUD, Perspektive, Fade, Türen und Spielerkollision |
| R12 | `county_underground_bar.gd` · `_set_door`, `_close_route` | Ja, drei Sequenz-Türen nach Wiederholungen und Abbruch geschlossen |
| R13 | `underground_bar_rooms.gd` · `_shaft`; `underground_bar_config.gd` · `STEP_COUNT`, `TURNS`, `RISE` | Ja, 30 Betonkeile, zwei Umdrehungen, 6 m Höhe und zentrale Säule |
| R14 | `underground_bar_rooms.gd` · `_shaft`, `_face_collision` | Ja, Rampenkollision und 2,2 m Kopffreiheit an 29 Messpunkten |
| R15 | `underground_bar_rooms.gd` · `helix`; `county_underground_bar.gd` · `_helix_look`, `_pose` | Ja, 9 Sekunden pro Richtung auf Radius 0,95 m mit stufengebundenen Fußschritten |
| R16 | `underground_bar_rooms.gd` · `_shaft`, `_foot`, `upper_door` | Ja, ebene Absätze und echte Türen |
| R17 | `underground_bar_rooms.gd` · `_main`, `_dome`, `_backbar`, `_counter` | Ja, Geometrie und Requisiten im Render geprüft |
| R18 | `underground_bar_rooms.gd` · `_hall`, `_lounge`, `_coat`, `_west_stairs`, `_restroom`, `_storage` | Ja, alle Räume und ihre Verbindungen in der Regressionsszene geprüft |
| R19 | `county_underground_bar.gd` · `controls`, `tick_player`; `player.gd` · `_physics_process`, `_render_and_sync` | Ja, Host und Gast kamen versetzt und gleichzeitig an und verließen die Bar |
| R20 | `underground_bar_rooms.gd` · `_shell`, `_wall_span`, `_dome`, `_shaft` | Ja, volumetrische Räume und doppelte Kuppelschale |
| R21 | `underground_bar_rooms.gd` · `_wall`, `_shaft`, `_west_stairs` | Ja, freie Durchgänge, geschlossene übrige Sichtlinien |
| R22 | `underground_bar_rooms.gd` · `_outer_shell` | Ja, separate Boden-, Wand- und Deckenhülle |
| R23 | `county_underground_bar.gd` · `build`; `underground_bar_config.gd` · `SHADOW` | Ja, dunkelvioletter Kamera-Hintergrund und eigene Umgebung |
| R24 | `county_underground_bar.gd` · `_update_view`, `_pose`; vorhandener SpringArm in `player.gd` | Ja, Kamera auf Innenpfad und Near-Plane 0,05 m |
| R25 | `underground_bar_rooms.gd` · `_shaft`, `upper_door` | Ja, geschlossene Wand hinter dem oberen Portal |
| F1 | R1–R4 | Ja |
| F2 | R8–R12 | Ja |
| F3 | R13–R16 | Ja |
| F4 | R17–R18 | Ja |
| F5 | R20–R25 | Ja, automatisierte Sichtstrahlen und Renderbilder |
| F6 | R12 | Ja |

## Test und Bedienung

Der Einzelspieler-Test bestand 32 Prüfungen einschließlich fünf aufeinanderfolgender Ein- und Ausstiege. Host und Gast bestätigten zwei Koop-Durchläufe, versetzt und gleichzeitig, mit konsistenten Positionen und geschlossenen Sequenz-Türen.

Einzelspieler-Regression aus dem Projektordner mit Godot 4.3 starten.

```text
godot --headless --path . --script res://tests/bar_rework_regression.gd
```

Der lokale ENet-Test nutzt zwei Godot-Prozesse auf Port 27979. `BAR_TEST_DIR` muss bei beiden auf denselben leeren Ordner zeigen. Zuerst den Host starten, auf die Datei `ready` warten und dann den Gast starten.

```text
godot --headless --path . --script res://tests/bar_rework_coop.gd -- host
godot --headless --path . --script res://tests/bar_rework_coop.gd -- guest
```

Debug-Befehle im Spiel

| Befehl | Aktion |
|---|---|
| `/bar house` | Zur Innenseite der Bar-Tür im Haus |
| `/bar stairs` | Direkt zum oberen Wendeltreppenabsatz |
| `/bar enter` | Eingangssequenz starten |
| `/bar exit` | Ausgangssequenz starten |

Die Sichtprüfung verwendet Kameraaufnahmen und Physikstrahlen. Schritte, Kollisionshöhen und die Türdurchgänge werden automatisiert geprüft. Eine manuelle Begehung aus jeder möglichen Spielerposition gehört nicht zum automatisierten Test.

## Ansichten aus Godot

[Hauptraum](../../county-navigation-test/bar-rework-screenshots/01-Hauptraum.png) · [Wendeltreppe](../../county-navigation-test/bar-rework-screenshots/02-Wendeltreppe.png) · [Westflur](../../county-navigation-test/bar-rework-screenshots/03-Westflur.png) · [Lounge](../../county-navigation-test/bar-rework-screenshots/04-Lounge.png) · [WC](../../county-navigation-test/bar-rework-screenshots/05-WC.png) · [Lager](../../county-navigation-test/bar-rework-screenshots/06-Lager.png)

## Optionale Details und Abweichungen

Flaschen verwenden MultiMeshes, die Bar-Geometrie wird über Sichtweite begrenzt, und entfernte Lichter werden ausgeschaltet. Es gibt keinen separaten gebackenen Occluder für den Komplex. Der reguläre braune Durchgang startet die Ausgangssequenz. Wer Treppenfuß und Lager mit freier Steuerung besichtigen möchte, kann über den Debug-Teleport zum oberen Absatz hinunterlaufen. Layout, Sequenzzeiten, zentrale Maße und Farbpalette stehen in der Konfiguration. Dekorative Detailmaße stehen bei den jeweiligen Modellen.

## Audioquellen

Die vier Freesound-Aufnahmen stehen unter CC0. Sie wurden für die Bar in Mono konvertiert. Pianoloop und Raumton wurden gefiltert und für die Wiedergabe in der Szene angepasst.

- Holzknarren von soundofsong. [door creak 1.wav](https://freesound.org/people/soundofsong/sounds/647646/)
- Gläser von AardsReal. [Glass Clink Free](https://freesound.org/people/AardsReal/sounds/842180/)
- Piano von deadrobotmusic. [Nostalgia Lofi Piano 2](https://freesound.org/people/deadrobotmusic/sounds/572574/)
- Raumton von artemditkovsky. [Room Tone Small Apartment](https://freesound.org/people/artemditkovsky/sounds/860933/)
