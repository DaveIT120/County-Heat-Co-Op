# County Heat audio recordings

The project ships mono WAV edits of these recordings. The edits select individual events, set playback levels, and trim or crossfade clip boundaries.

| In-game audio | Recording and author | License |
| --- | --- | --- |
| Pistol, rifle, shotgun | Vincent Sevedge (Tabasco), `cz.wav`, `sks.wav`, `mosin.wav` and `shotty.wav` from [Gunshot Sounds](https://opengameart.org/content/gunshot-sounds) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), per the license bundled with the archive |
| Shotgun (`shotgun_*.wav`) | Layered for this project from `shotty.wav` above, the car blast below and synthesized crack, boom and echo; `pump_rack.wav` is synthesized | CC BY 3.0 (Vincent Sevedge) |
| Suppressed shot | Clutvh, [silenced pistol shot](https://freesound.org/people/Clutvh/sounds/627087/) | CC0 |
| Concrete steps and landing | Yoyodaman234, [concrete footstep 2](https://freesound.org/people/Yoyodaman234/sounds/166508/) | CC0 |
| Stone walking and running | Fission9, [Hiking Boot Footsteps on Stone](https://freesound.org/people/Fission9/sounds/521590/) | CC0 |
| Gravel walking and running | Nox_Sound, [Footsteps Boots Gritty Ground](https://freesound.org/people/Nox_Sound/sounds/530589/) | CC0 |
| Blood and gore (`gore_*.wav`) | Synthesized for this project | Own work |
| Glass | unfa, [Glass Break](https://freesound.org/people/unfa/sounds/221528/) | CC0 |
| Repair | Anthousai, [wrench 02.wav](https://freesound.org/people/Anthousai/sounds/399011/) | CC0 |
| Engine | GiocoSound, [Car Engine Outside Idle](https://freesound.org/people/GiocoSound/sounds/401552/) | CC0 |
| Siren | conleec, [Police Siren Start Away](https://freesound.org/people/conleec/sounds/159750/) | CC0 |
| Car blast | eardeer, [explosion high to low](https://freesound.org/people/eardeer/sounds/402006/) | CC0 |
| Car door | ninebilly, [car door close.wav](https://freesound.org/people/ninebilly/sounds/173009/) | CC0 |
| Reload | michorvath, [9mm pistol load and chamber](https://freesound.org/people/michorvath/sounds/427593/) | CC0 |
| Gear handling | Joao_Janz, [Clothes Rustling Movement](https://freesound.org/people/Joao_Janz/sounds/493505/) | CC0 |
| Melee swing and throwing | zapsplat.com, [Bamboo swoosh through air](https://freesound.org/people/zapsplat.com/sounds/719637/) | CC0 |
| Door and lock handling | janacp, [Door unlocking.flac](https://freesound.org/people/janacp/sounds/372895/) | CC0 |
| Radio | BaDoink, [Acoustic Guitar Loop](https://freesound.org/people/BaDoink/sounds/539128/) and [Rock Pattern Key of E](https://freesound.org/people/BaDoink/sounds/545902/) | CC0 |
| Electric train arrival | Mihacappy, [trainarrive.wav](https://freesound.org/people/Mihacappy/sounds/828151/) | CC0 |
| Train door warning and departure | Johan_G, [Stockholm commuter train from platform.wav](https://freesound.org/people/Johan_G/sounds/496169/) | CC0 |
| Chase music (Fahndung) | Ted Kerr (Wolfgang_), [Chase!](https://opengameart.org/node/81088), `assets/audio/music/chase.ogg` | CC0 |
| Ruhige Fassung beim Entkommen | aus „Chase!“ (Ted Kerr, CC0) abgeleitet mit `tools/music/make_calm_chase.py`: `assets/audio/music/chase_calm.ogg` | CC0 |
| Radio in der ersten Wohnung | selbst komponiert und gerechnet mit `tools/music/make_radio.py`: Regenfenster, Mitternachtskaffee, Morgensonne | eigenes Werk |
| Boxring: Publikum, Jubel, Glocke (`ring_crowd`, `ring_cheer`, `ring_bell`) | selbst gerechnet mit `tools/music/make_ring.py` | eigenes Werk |
| Katalog-Meldung (`unlock`, `unlock_big`) | selbst gerechnet mit `tools/music/make_unlock.py` | eigenes Werk |
| Laseruhr und Schlösser (`gun/laser_on`, `gun/laser_burn`, `gun/lock_break`) | selbst gerechnet mit `art/make_laser.py` | eigenes Werk |
| Nachladen und Waffe ansehen (`gun/*.wav`) | selbst gerechnet mit `art/make_gun_foley.py` | eigenes Werk |
| Karaoke in Kurogane (`music/karaoke_*.ogg`) | selbst gerechnet mit `tools/music/make_karaoke.py`, eigene Melodien | eigenes Werk |
| Continuous rail and cabin sound | soundofsong, [on train.wav](https://freesound.org/people/soundofsong/sounds/650570/) | CC0 |

[Creative Commons CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)

## water/
Selbst berechnet mit `tools/sounds/make_water.py` (keine fremden Aufnahmen): `splash_1/2`, `stroke`, `bubbles_1/2`, `under` (Schleife).

## shots/
Schüsse aller Waffen: [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library) von Ben Jaszczak und Team (Still North Media), CC0 1.0. Geladen aus der Kopie [buddingmonkey/FreeFirearmsSFXLibrary](https://github.com/buddingmonkey/FreeFirearmsSFXLibrary) (Lizenzdatei CC0 liegt dort bei). Geschnitten, gestimmt und gemischt mit `tools/sounds/make_guns.py`; dort steht je Waffe, welche Aufnahme benutzt wird. `flame_*` ist berechnet, `rocket_*` und `tank_*` sind aus Aufnahme und berechnetem Schub gemischt.

## arms/ (Nahkampf)
`blade_swing_*`, `heavy_swing_*`, `blade_hit_*`, `fist_hit_*`, `club_hit_*`, `clash_*`: selbst berechnet mit `tools/sounds/make_fight.py`.
