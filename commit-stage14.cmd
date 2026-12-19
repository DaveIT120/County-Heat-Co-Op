@echo off
cd /d "C:\Users\domin\Documents\Codex\County-Heat-Co-Op"
set OUT=D:\Programs_D\blender-setup\git-commit-stage14.txt
call :main > "%OUT%" 2>&1
echo Fertig. Ergebnis: %OUT%
type "%OUT%"
pause
exit /b

:main
rem Nur lokal committen, nichts pushen. Sechs getrennte Commits.
set S=D:\Programs_D\blender-setup
robocopy "%S%\stage14" "C:\Users\domin\Documents\Codex\County-Heat-Co-Op" /E /NFL /NDL /NJH /NP

call :patch 1 || exit /b 1
git add -- heist_central/central_security.gd heist_central/central_scenario.gd heist_central/central_layout.gd tests/swat_tactics.gd
git commit -m "SWAT assault moves as a squad and stops getting stuck" -m "Each SWAT squad now surrounds the closest player in an arc instead of all walking the same route to one point: shield carriers take the ends of the arc so they never stand in a rifleman's line of fire, riflemen fill the middle with spacing, medics stay behind. Squadmates get route penalties so they spread over different paths, units keep apart from each other, the leader slows down until the squad catches up, and a stuck unit side-steps and replans around the blocked edge. The patrol graph now walks around the courtyard fountain (the yard_south-yard_lane edge went straight through it, which is where SWAT got stuck). New test tests/swat_tactics.gd."

call :patch 2 || exit /b 1
git add -- heist_central/heist_central.gd unlock_popup.gd outfit_catalog.gd inventory_icon.gd coop.gd
git commit -m "Vesper's hat: unlock popup, inventory item and free catalog entry" -m "Every crew member who finishes the Uhrwerk heist for the first time unlocks Vespers alter Zylinder: it goes into the inventory (or straight onto the head if the inventory is full), appears in the clothing catalog for free, and a small FREIGESCHALTET popup with the hat icon is shown. The inventory has a new top hat icon."

call :patch 3 || exit /b 1
git add -- county_display_settings.gd coop.gd
git commit -m "Display mode setting: borderless (default), fullscreen, windowed" -m "New 'Anzeige' option at the top of the settings menu. Saved in user://county_display.cfg."

call :patch 4 || exit /b 1
git add -- tools/voices/lines_en.json assets/voice/vesper/071.wav assets/voice/vesper/072.wav assets/voice/kranich/005.wav assets/voice/kranich/006.wav assets/voice/kranich/007.wav assets/voice/kranich/008.wav
git commit -m "New Vesper and boss voice lines in English" -m "The six newer lines (drill parts, director key, roof fight coin toss) were still German; re-rendered with the same English Kokoro voices as the rest."

call :patch 5 || exit /b 1
git add -- heist_central/central_materials.gd heist_central/central_vault.gd heist_central/central_shell.gd heist_central/central_tower.gd
git commit -m "Open service roller door now also looks open" -m "Mesh batching baked the roller door's slats into the room mesh, so opening it only moved the collision and the door kept looking closed. Moving doors are now excluded from batching, and the open roller door stops just above the opening."

call :patch 6 || exit /b 1
git add -- heist_central/heist_central.gd assets/audio/heist/alarm_bell.wav assets/audio/heist/SOURCES.md
git commit -m "Quieter alarm with a softer two-tone sound" -m "The bright bell is replaced by a soft falling two-tone chime (A4 to F4), and the alarm plays about 8-9 dB quieter."

git log --oneline -8
exit /b 0

:patch
set P=%S%\stage14-%1.patch
git apply --whitespace=nowarn "%P%" && exit /b 0
git apply --ignore-whitespace --whitespace=nowarn "%P%" && exit /b 0
git apply --3way --whitespace=nowarn "%P%" && exit /b 0
echo PATCH %1 FEHLGESCHLAGEN - ab hier nichts committet. Bitte diese Datei an Claude schicken.
git status --short
exit /b 1
