#!/usr/bin/env python3
"""Schneidet Noto Sans CJK JP Black (SIL OFL) auf die Zeichen zu, die Kurogane braucht: assets/kurogane_font.otf"""
import os, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
text = "".join(open(os.path.join(ROOT, f), encoding="utf-8").read() for f in ("kurogane.gd", "kuro_life.gd", "kuro_data.gd", "county_building.gd", "county_brawl.gd", "assets/kuro_stories.json"))
wanted = "".join(sorted(set(text) | set(map(chr, range(32, 127))) | set("ÄÖÜäöüß„“‚‘–·…×$€")))
subprocess.run([sys.executable, "-m", "fontTools.subset", "/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc", "--font-number=0", "--text=" + wanted.replace("\n", ""), "--layout-features=*", "--output-file=" + os.path.join(ROOT, "assets/kurogane_font.otf")], check=True)
print(len(wanted), "Zeichen", os.path.getsize(os.path.join(ROOT, "assets/kurogane_font.otf")))
