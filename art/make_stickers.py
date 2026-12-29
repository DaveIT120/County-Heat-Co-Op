"""Zeichnet den Aufkleberbogen textures/stickers.png (6 x 4 Felder). Alle Motive sind selbst entworfen."""
import math, os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
S = 512
OUT = 160
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
def poly(d, pts, fill): d.polygon([(x*S, y*S) for x, y in pts], fill=fill)
def disc(d, x, y, r, fill, ry=None): ry = ry or r; d.ellipse([(x-r)*S, (y-ry)*S, (x+r)*S, (y+ry)*S], fill=fill)
def box(d, x0, y0, x1, y1, fill, r=0.0): d.rounded_rectangle([x0*S, y0*S, x1*S, y1*S], r*S, fill=fill)
def line(d, pts, fill, w): d.line([(x*S, y*S) for x, y in pts], fill=fill, width=int(w*S), joint="curve")
def text(d, value, size, fill, y=0.5, x=0.5): d.text((x*S, y*S), value, font=ImageFont.truetype(FONT, int(size*S)), fill=fill, anchor="mm")
def star(n, r0, r1, cx=0.5, cy=0.5, turn=-90): return [(cx+math.cos(math.radians(turn+i*180/n))*(r0 if i%2==0 else r1), cy+math.sin(math.radians(turn+i*180/n))*(r0 if i%2==0 else r1)) for i in range(n*2)]
def heart(cx, cy, k): return [(cx+k*16*math.sin(t)**3/16, cy-k*(13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t))/16) for t in [i*math.tau/60 for i in range(60)]]
INK = "#17191c"
def s_star(d): poly(d, star(5, .40, .17), "#ffc933"); poly(d, star(5, .24, .10), "#fff0a8")
def s_heart(d): poly(d, heart(.5, .47, .36), "#e8243c"); disc(d, .37, .36, .055, "#ff9aa6")
def s_skull(d):
    disc(d, .5, .43, .30, "#f1ede0"); box(d, .34, .60, .66, .82, "#f1ede0", .05)
    for x in (.385, .615): disc(d, x, .45, .085, INK)
    poly(d, [(.5, .53), (.455, .61), (.545, .61)], INK)
    for x in (.42, .5, .58): line(d, [(x, .68), (x, .82)], INK, .02)
def s_flame(d):
    poly(d, [(.5, .08), (.62, .28), (.72, .24), (.80, .52), (.76, .74), (.62, .88), (.38, .88), (.24, .74), (.20, .52), (.32, .36), (.40, .44)], "#f0532d")
    poly(d, [(.52, .38), (.66, .60), (.62, .78), (.5, .86), (.37, .77), (.36, .60), (.45, .64)], "#ffc933")
def s_bolt(d): poly(d, [(.58, .08), (.24, .54), (.46, .54), (.38, .92), (.76, .42), (.54, .42), (.68, .08)], "#ffd91f")
def s_smile(d):
    disc(d, .5, .5, .39, "#ffd23e")
    for x in (.37, .63): disc(d, x, .41, .045, INK, .075)
    d.arc([.28*S, .32*S, .72*S, .74*S], 20, 160, fill=INK, width=int(.045*S))
def s_crown(d):
    poly(d, [(.14, .30), (.32, .50), (.5, .18), (.68, .50), (.86, .30), (.80, .78), (.20, .78)], "#f0b92e"); box(d, .20, .70, .80, .80, "#c98a1a")
    for x, c in ((.35, "#d02027"), (.5, "#2563d9"), (.65, "#2f9e44")): disc(d, x, .62, .04, c)
def s_dice(d):
    box(d, .15, .15, .85, .85, "#f6f4ee", .10)
    for x, y in ((.32, .32), (.68, .32), (.5, .5), (.32, .68), (.68, .68)): disc(d, x, y, .065, "#c4161c")
def s_13(d): disc(d, .5, .5, .40, INK); disc(d, .5, .5, .35, "#f4f4f0"); text(d, "13", .40, INK)
def s_paw(d):
    disc(d, .5, .64, .19, INK, .16)
    for x, y in ((.24, .46), (.40, .28), (.60, .28), (.76, .46)): disc(d, x, y, .085, INK, .11)
def s_bomb(d):
    disc(d, .46, .58, .30, INK); box(d, .56, .24, .70, .38, INK, .02); line(d, [(.63, .26), (.70, .16), (.80, .18)], "#a98149", .03); poly(d, star(6, .10, .04, .82, .17), "#ffb020"); disc(d, .36, .48, .06, "#5c6570")
def s_rad(d):
    disc(d, .5, .5, .40, "#ffd21f")
    for a in (90, 210, 330): d.pieslice([.17*S, .17*S, .83*S, .83*S], a-30, a+30, fill=INK)
    disc(d, .5, .5, .10, "#ffd21f"); disc(d, .5, .5, .06, INK)
def s_eye(d):
    poly(d, [(.08, .5), (.28, .30), (.5, .23), (.72, .30), (.92, .5), (.72, .70), (.5, .77), (.28, .70)], "#f4f4f0"); disc(d, .5, .5, .20, "#25a0c7"); disc(d, .5, .5, .10, INK); disc(d, .56, .43, .035, "#ffffff")
def s_lips(d):
    poly(d, [(.08, .48), (.34, .30), (.5, .38), (.66, .30), (.92, .48), (.70, .70), (.5, .76), (.30, .70)], "#d3174a"); poly(d, [(.18, .49), (.5, .46), (.82, .49), (.5, .56)], "#5c0a22")
def s_flower(d):
    for i in range(6): disc(d, .5+.22*math.cos(i*math.tau/6), .5+.22*math.sin(i*math.tau/6), .15, "#ff69b4")
    disc(d, .5, .5, .13, "#ffd23e")
def s_dollar(d): box(d, .08, .26, .92, .74, "#3f8f55", .03); box(d, .13, .31, .87, .69, "#8fd19a", .02); disc(d, .5, .5, .15, "#3f8f55"); text(d, "$", .22, "#eaf7e6")
def s_moon(d):
    disc(d, .46, .5, .36, "#ffe08a"); disc(d, .60, .42, .30, (0, 0, 0, 0)); poly(d, star(4, .10, .035, .74, .34), "#ffe08a")
def s_cactus(d):
    box(d, .42, .14, .58, .88, "#2f9e44", .08); box(d, .20, .34, .31, .60, "#2f9e44", .05); box(d, .20, .50, .50, .60, "#2f9e44", .04); box(d, .69, .26, .80, .50, "#2f9e44", .05); box(d, .50, .40, .80, .50, "#2f9e44", .04)
    for y in (.24, .36, .66, .78): disc(d, .5, y, .014, "#d8f5c0")
def s_heat(d): box(d, .05, .30, .95, .70, "#c4161c", .06); text(d, "HEAT", .28, "#fff4d6")
def s_county(d): box(d, .04, .26, .96, .74, "#1d3a66", .05); text(d, "COUNTY", .19, "#ffffff", .42); text(d, "CREW", .19, "#ffc933", .61)
def s_hole(d):
    random.seed(4); poly(d, [(.5+math.cos(i*math.tau/18)*(.40 if i%2 else .22+.05*random.random()), .5+math.sin(i*math.tau/18)*(.40 if i%2 else .22)) for i in range(18)], "#aeb6bb"); disc(d, .5, .5, .17, "#4a5055"); disc(d, .5, .5, .12, "#0b0c0d")
def s_fish(d):
    poly(d, [(.10, .5), (.28, .32), (.36, .5), (.28, .68)], "#f4f4f0"); disc(d, .22, .47, .025, INK); line(d, [(.34, .5), (.84, .5)], "#f4f4f0", .035)
    for x, h in ((.44, .16), (.55, .13), (.66, .10)): line(d, [(x+.04, .5-h), (x, .5), (x+.04, .5+h)], "#f4f4f0", .03)
    poly(d, [(.80, .5), (.93, .34), (.89, .5), (.93, .66)], "#f4f4f0")
def s_ghost(d):
    disc(d, .5, .40, .28, "#f4f4ff"); poly(d, [(.22, .40), (.78, .40), (.78, .86), (.685, .76), (.59, .86), (.5, .76), (.41, .86), (.315, .76), (.22, .86)], "#f4f4ff")
    for x in (.41, .59): disc(d, x, .40, .045, INK, .065)
    disc(d, .5, .54, .04, INK, .055)
def s_flag(d):
    box(d, .10, .16, .90, .84, "#f4f4f0")
    for i in range(6):
        for j in range(5):
            if (i+j) % 2 == 0: d.rectangle([(.10+i*.8/6)*S, (.16+j*.68/5)*S, (.10+(i+1)*.8/6)*S, (.16+(j+1)*.68/5)*S], fill=INK)
ALL = [s_star, s_heart, s_skull, s_flame, s_bolt, s_smile, s_crown, s_dice, s_13, s_paw, s_bomb, s_rad, s_eye, s_lips, s_flower, s_dollar, s_moon, s_cactus, s_heat, s_county, s_hole, s_fish, s_ghost, s_flag]
sheet = Image.new("RGBA", (6*OUT, 4*OUT), (255, 255, 255, 0))
for i, draw in enumerate(ALL):
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0)); draw(ImageDraw.Draw(art))
    art = art.resize((int(S*.90), int(S*.90)), Image.LANCZOS); pad = Image.new("RGBA", (S, S), (0, 0, 0, 0)); pad.paste(art, ((S-art.width)//2,)*2)
    # weißer Rand wie bei einem gestanzten Aufkleber
    rim = pad.getchannel("A").filter(ImageFilter.MaxFilter(21)).filter(ImageFilter.GaussianBlur(1.5))
    tile = Image.new("RGBA", (S, S), (255, 255, 255, 0)); tile.paste((250, 249, 244, 255), (0, 0), rim); tile.alpha_composite(pad)
    if draw in (s_hole,): tile = pad
    sheet.paste(tile.resize((OUT, OUT), Image.LANCZOS), ((i % 6)*OUT, (i//6)*OUT))
sheet.save(os.path.join(os.path.dirname(__file__), "..", "textures", "stickers.png"), optimize=True)
