# Underground Bar – Figuren

In der Bar arbeiten sechs eigene Figuren im Block-Stil der übrigen NPCs. Alle werden aus `crew_model.gd` gebaut. Dazu kommen Hörner, Flügel, Schwänze, Haare und Röcke. Die Frauen haben eine eigene Sanduhr-Figur und freundlichere Gesichtszüge, alle tragen Rot. Flügel und Schwänze bewegen sich im Leerlauf.

| Figur | Rolle | Platz | Spezialität |
|---|---|---|---|
| Vesper | Besitzer der Bar, immer da, gotisch mit Zylinder | Hinter der Theke | Drinks, Neuigkeiten, Auszahlung |
| Valerie | Händlerin | Wechselnd | Villen, Lohn +40 % |
| Mila | Händlerin | Wechselnd | Häuser in der Nähe, Lohn −20 % |
| Ronja | Händlerin, Leibwächterin | Wechselnd | Schwere 3-Sterne-Häuser, Lohn +30 % |
| Rosalie | Händlerin, Darling-Figur | Wechselnd | Billige Jobs, ein Dietrich gratis beim Annehmen |
| Margot | Händlerin | Wechselnd | $250 Tresor-Bonus |

## Tagesrotation

Pro Spieltag sitzen drei der fünf Händlerinnen in der Bar. Die Besetzung ergibt sich nur aus der Tagesnummer der Spieluhr, deshalb sehen Host und Gast ohne Abstimmung dieselben Figuren. Die drei Plätze sind das Ledersofa in der Lounge, der linke Barhocker und die rechte Seitengalerie im Hauptraum.

## Aufträge

Jede anwesende Händlerin bietet zwei Häuser an. Die Crew hat immer nur einen aktiven Auftrag. Nach dem Annehmen setzen beide Spieler einen Wegpunkt zum Zielhaus. Sobald dort Beute freigelegt wird, gilt der Auftrag als erfüllt. Abgeliefert wird bei der Auftraggeberin oder bei Vesper. Jeder Spieler der Crew erhält den vollen Lohn und etwas Erfahrung. Der Host entscheidet über alle Aktionen, Gäste schicken Anfragen per RPC.

## Darling

Ein Spieler, dessen Profilname `Dowompi` lautet, ist Rosalies „Darling“. Die Groß- und Kleinschreibung spielt keine Rolle. Nur Rosalie behandelt ihn so: eigene Begrüßungen und Annahme-Zeilen und zwei zusätzliche Dialogoptionen. Mit „Hast du was für mich?“ gibt es einmal pro Spieltag $150. Wer mit Darling unterwegs ist, wird von allen Figuren daran erinnert. Welche Figur die Darling-Figur ist, legt `DARLING = true` in ihrer Datei fest. Den Namen ändert man in `bar_cast/cast_pack.gd` unter `DARLING_NAME`.

## Dateien

| Datei | Inhalt |
|---|---|
| `bar_cast/cast_pack.gd` | Liste der Figurendateien, Plätze, Anzahl pro Tag, Darling-Name |
| `bar_cast/characters/*.gd` | Eine Datei pro Figur mit Name, Aussehen, Spezialität und allen Dialogzeilen |
| `bar_cast/cast_style.gd` | Bausteine wie Sanduhr-Figur, Gesichtszüge, Zylinder, Hörner, Flügel, Schwanz, Haare, Röcke und Stiefel |
| `bar_cast/cast_member.gd` | Körper, Interaktion, Kollision und Leerlauf-Animation einer Figur |
| `bar_cast/bar_cast.gd` | Rotation, Aufträge, Darling-Erkennung, Dialog und Koop-Sync |

Eine Figur tauscht man aus, indem man ihre Datei in `bar_cast/characters/` ersetzt. Name, Aussehen und Zeilen liegen nur dort.

## Entfernen

Den Ordner `bar_cast/` löschen. Die Bar lädt das Figurenpaket nur, wenn `res://bar_cast/bar_cast.gd` existiert. Alle anderen Stellen prüfen vorher, ob das Paket da ist. Ohne den Ordner läuft die Bar unverändert weiter. Das bestätigt `tests/bar_rework_regression.gd`, wenn der Ordner fehlt. Einzelne Figuren lassen sich entfernen, indem man ihre Datei löscht. `cast_pack.gd` überspringt fehlende Dateien.

## Test und Debug

```text
godot --headless --path . --script res://tests/bar_cast_regression.gd
godot --headless --path . --script res://tests/bar_cast_coop.gd -- host
godot --headless --path . --script res://tests/bar_cast_coop.gd -- guest
godot --path . --script res://tests/render_bar_cast.gd
```

Der Koop-Test braucht wie `bar_rework_coop.gd` die Variable `BAR_TEST_DIR` auf denselben leeren Ordner bei beiden Prozessen. Das Render-Skript speichert Bilder aller Figuren nach `user://cast_*.png`.

| Befehl | Aktion |
|---|---|
| `/bar cast` | Vor Vesper an die Theke und heutige Besetzung anzeigen |
| `/bar rotate` | Besetzung einen Tag weiterschalten (nur Host) |

## Licht, Musik und Flackern

- **Licht:** Das Barlicht ist warm statt lila. Die Farben `AMBIENT`, `SHADOW` und `PINK` stehen in `underground_bar_config.gd`.
- **Musik:** Die Barmusik läuft über den Audio-Bus `Musik` und hat in den Einstellungen einen eigenen Regler.
- **Flackern:** Die Böden und Decken benachbarter Räume liegen um wenige Millimeter versetzt. Die Wandstücke über Türen sitzen etwas zurück, Wandenden und Holzverkleidung enden im Türrahmen. So liegen keine sichtbaren Flächen mehr deckungsgleich übereinander. `tests/zfight_scan.gd` listet alle übrigen Paare.
