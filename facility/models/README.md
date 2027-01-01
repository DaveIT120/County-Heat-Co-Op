# Modelle der Kreaturen

Eigene Entwürfe, erzeugt von `tools/creatures/make.py` (Python mit numpy, scipy, scikit-image, fast-simplification, Pillow):

    python3 tools/creatures/make.py          # alle
    python3 tools/creatures/make.py 096      # eine

Eine Kreatur kommt nur vor, wenn hier ihre Datei `<Nummer>.glb` liegt. Zum Austauschen die Datei ersetzen:

- Format .glb, Maße in Metern, Füße auf Höhe 0, Blick nach +z, höchstens etwa 15.000 Dreiecke
- Animationen (der Name muss das Wort enthalten): idle, walk, run, attack, dazu sit und death. Fehlende werden durch idle ersetzt.
- Drehung und Höhe lassen sich mit `TURN` und `HEIGHT` in `facility/beast.gd` anpassen
- Bei fremden Modellen Quelle und Lizenz hier eintragen

`tools/creatures/more.py` erzeugt 457, 009, 217, 066, 250, 822, 822k (Ableger), 008, 1360, 3199, 3199e (Ei) und 990.
