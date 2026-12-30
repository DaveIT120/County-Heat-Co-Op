extends RefCounted
## Alles, was es in Kurogane zu erleben gibt, als Listen: Läden, Gerichte, Schlüsselfächer, Schlägergruppen, Turnier,
## Kampfstile, Omikuji und die Punkte im Kurogane-Pass. Figuren, Namen und Texte sind eigene Erfindungen.
## Benutzt von kuro_life.gd; die Nebengeschichten stehen in assets/kuro_stories.json.

## Ort: [Art, Name, Schriftzug, Ziel in der Stadt, Farbe]
const VENUES := [
	["karaoke","Karaoke Mondkatze","カラオケ 月猫",Vector2(-300,1150),"#ff4fd0"],
	["karaoke","Karaoke Bühne Sieben","カラオケ 七番",Vector2(-640,1290),"#8f7bff"],
	["arcade","Spielhalle Pixelgott","ゲーム 電神",Vector2(-390,1210),"#4fd8ff"],
	["arcade","Spielhalle Turbo","ゲーム ターボ",Vector2(-60,970),"#5dffb0"],
	["batting","Schlagkäfig Volltreffer","バッティング 大当",Vector2(-230,1290),"#ffd23e"],
	["dice","Würfelstube Zum Glatzkopf","丁半 賭場",Vector2(-480,1330),"#ff3b46"],
	["ramen","Ramen Schwarzer Drache","黒龍ラーメン",Vector2(-250,1110),"#ff3b46"],
	["sushi","Sushi Dreizehnte Welle","寿司 十三波",Vector2(-160,1200),"#4fd8ff"],
	["tako","Takoyaki Achtarm","たこ焼き 八",Vector2(-420,1120),"#ff8a2e"],
	["yaki","Yakitori Rauchzeichen","焼き鳥 煙",Vector2(-560,1190),"#ffd23e"],
	["okono","Okonomiyaki Mama Fuji","お好み焼 富士",Vector2(-700,960),"#ff8a2e"],
	["curry","Curry Vulkan","カレー 火山",Vector2(-860,1210),"#ffb03a"],
	["bento","Bento am Bahnhof","駅弁 黒金",Vector2(80,900),"#5dffb0"],
	["cafe","Café Nachteule","喫茶 夜梟",Vector2(-120,1060),"#8f7bff"],
	["lockers","Schließfächer am Bahnhof","コインロッカー",Vector2(108,985),"#4fd8ff"],
	["master_wind","Dojo Zum Wirbelwind","道場 旋風",Vector2(-760,1130),"#4fd8ff"],
	["master_bull","Dojo Zum Bullen","道場 猛牛",Vector2(-140,1430),"#ff8a2e"],
]

## Laden: [[Gericht, Preis, Gesundheit, Glut 0–1], …]
const MENU := {
	"ramen":[["Tonkotsu-Ramen",14,45,0.25],["Höllen-Miso-Ramen",18,55,0.45],["Gyoza, sechs Stück",9,25,0.10]],
	"sushi":[["Lachs-Nigiri",12,28,0.10],["Thunfischbauch",32,60,0.35],["Gurkenrolle für Vorsichtige",6,15,0.0]],
	"tako":[["Takoyaki klassisch",8,24,0.10],["Takoyaki mit Käse",10,32,0.15],["Russisches Takoyaki (eins ist scharf)",11,20,0.60]],
	"yaki":[["Hähnchenspieß",7,20,0.10],["Lauch-Huhn-Spieß",8,24,0.10],["Gemischte Platte mit Malzlimo",22,58,0.30]],
	"okono":[["Okonomiyaki Schwein",13,42,0.20],["Okonomiyaki Meer",16,46,0.20],["Alles-drauf-Pfannkuchen",24,75,0.35]],
	"curry":[["Curry mild",10,34,0.10],["Katsu-Curry",16,52,0.25],["Vulkan-Curry Stufe 10",20,30,1.0]],
	"bento":[["Makunouchi-Bento",12,38,0.10],["Aal-Bento",26,64,0.35],["Onigiri-Paar",5,16,0.0]],
	"cafe":[["Siphon-Kaffee",6,10,0.35],["Fruchtsandwich",9,24,0.10],["Napolitan-Spaghetti",13,40,0.15]],
}
const COOKS := {"ramen":"Meister Goro","sushi":"Frau Shiomi","tako":"Achtarm-Ken","yaki":"Oma Tatsu","okono":"Mama Fuji","curry":"Professor Kare","bento":"Herr Ekiben","cafe":"Yoru",
	"karaoke":"Momo","arcade":"Bitto","batting":"Trainer Homura","dice":"Glatzkopf-Gen","lockers":"","master_wind":"Meisterin Kazane","master_bull":"Meister Dosukoi"}

## Schließfach: Buchstabe + Nummer kommt aus der Reihenfolge. Geld (Zahl) oder Gegenstand.
const LOCKERS := [80,&"bandage",&"antique_coin",&"stim_power",150,&"brass_knuckles",&"first_aid",&"gold_watch",60,&"stim_tough",&"smoke_grenade",&"lockpick",&"pearl_necklace",
	220,&"stim_regen",&"bat",&"heavy_vest",&"cash_bundle",&"stim_speed",&"coin_album",&"molotov",300,&"diamond_ring",&"stim_full",&"scarab_amulet",&"gold_ingot"]

const PLUSH := ["Bulldogge Botchan","Tintenfisch Ikabo","Maneki der Dicke","Onigiri-Kun","Shiba im Regenmantel","Roboter TX-9","Schildkröte Express","Daruma mit Bart","Goldener Karpfen","Kugelfisch Fugu-san"]

## Schläger, die einem in den Straßen auflauern: [Name, Schriftzug, wie viele, Leben, Geld, Kleidung, Sprüche]
const THUGS := [
	["Halbstarke vom Bahnhof","駅前の不良",[2,3],85,40,[&"track_jacket",&"red_track_jacket"],["Hey, das ist unsere Bank! Und unser Mülleimer!","Hübsche Schuhe. Welche Größe?"]],
	["Betrunkene Angestellte","酔っぱらい",[2,3],75,70,[&"navy_suit",&"white_shirt"],["Der Chef hat Nein gesagt! Dann sage ich jetzt Ja!","Kampf! Und danach Ramen!"]],
	["Schläger der Kurokawa-gumi","黒川組",[2,4],115,110,[&"navy_suit",&"red_suit"],["Du atmest unsere Luft. Das kostet.","Der Boss will dich kennenlernen. Waagerecht."]],
	["Blutrote Lotosbande","紅蓮隊",[3,4],100,90,[&"leather_jacket",&"red_track_jacket"],["Drei gegen einen? Klingt fair. Für uns.","Lauf ruhig, wir haben Roller."]],
	["Geldeintreiber","取り立て屋",[2,2],140,160,[&"county_blazer",&"navy_suit"],["Du schuldest uns nichts? Das ändern wir.","Unterschreib hier. Oder da. Oder am Boden."]],
	["Falsche Mönche","偽坊主",[2,3],95,80,[&"grey_hoodie",&"black_hoodie"],["Spende für den Tempel? Welcher Tempel? Hör auf zu fragen!","Erleuchtung gibt es heute mit der Faust."]],
	["Ex-Ringer","元力士",[1,2],210,190,[&"white_tee",&"flannel_shirt"],["Ich hab heute schon elf Schüsseln gegessen. Du bist der Nachtisch."]],
	["Möchtegern-Influencer","迷惑系",[2,3],70,60,[&"pink_hoodie",&"denim_jacket"],["Wir sind live! Lächeln für 14 Zuschauer!","Prank! Nein, doch nicht. Wirklich nicht."]],
]
## Der Riese: läuft herum und trägt das Geld aller, die er umgehauen hat.
const GIANT := ["Der Sparkassen-Bär","貯金熊",420,["Ich spare auf ein Haus. Du hilfst mir.","Taschen leer oder Zähne leer?"]]

## Käfigturnier: [Name, Schriftzug, Leben, Können, Preisgeld]
const CAGE_FEE := 100
const CAGE := [["Nudelarm Nobu","麺腕ノブ",95,0.32,120],["Die Quittung","領収書",125,0.45,220],["Zwillingsfaust Rin","双拳リン",150,0.58,380],
	["Beton-Bunta","鉄筋ブンタ",195,0.70,650],["Der stille Drache","黙龍",250,0.86,1500]]

## Kampfstil: Schaden, Kraftverbrauch, eingesteckter Schaden
const STYLES := {
	"raufer":{"name":"Raufer","kanji":"喧嘩","tint":"#7fd4ff","harm":1.0,"cost":1.0,"hurt":1.0,"text":"Ausgewogen."},
	"wirbel":{"name":"Wirbelwind","kanji":"旋風","tint":"#ff6ad5","harm":0.78,"cost":0.55,"hurt":1.0,"pace":0.72,"text":"Schnell und ausdauernd, aber leichter."},
	"bulle":{"name":"Bulle","kanji":"猛牛","tint":"#ffb03a","harm":1.30,"cost":1.45,"hurt":0.72,"pace":1.15,"text":"Hart und zäh, aber langsam."},
}
const LESSONS := {"master_wind":["wirbel",600],"master_bull":["bulle",900]}
const FINISH := [["Eisenfaust","鉄拳"],["Mondsichel","三日月"],["Donnerschlag","雷撃"],["Drachensprung","龍跳"],["Feierabend","終業"]]

## Omikuji: [Stufe, Schriftzug, Spruch, Geld, Glut]
const FORTUNES := [["Großes Glück","大吉","Heute gewinnt sogar dein Schatten.",120,1.0],["Glück","吉","Ein Fremder schuldet dir bald etwas.",60,0.7],["Mittleres Glück","中吉","Links abbiegen. Immer.",30,0.5],
	["Kleines Glück","小吉","Du findest eine Münze. Hier ist sie.",1,0.3],["Glück am Ende","末吉","Es wird gut. Nur nicht heute.",10,0.2],["Pech","凶","Trag heute keine weißen Schuhe.",0,0.4],["Großes Pech","大凶","Bleib im Bett. Zu spät? Dann kämpf wenigstens.",0,1.0]]

## Kurogane-Pass: [Schlüssel, Titel, wie viele, Geld, Welt-XP]
const PASS := [["food","Schlemmer: alle Gerichte probiert",24,900,60],["lockers","Schlüsselmeister: alle Fächer geöffnet",26,1200,80],["stories","Herz von Kurogane: alle Nebengeschichten",14,2000,120],
	["plush","Kuscheltiersammler: alle Greifautomaten-Preise",10,700,50],["songs","Goldkehle: 85 Punkte in jedem Lied",3,600,40],["batting","Volltreffer: 8 von 10 Bällen",1,300,20],
	["punch","Automatenschreck: 900 Punkte am Boxautomaten",1,300,20],["cage","Champion im Drachenkäfig",1,1500,80],["styles","Zwei Meister, zwei Stile",2,500,40],["thugs","Straßenlegende: 25 Schlägereien gewonnen",25,1500,80],["giant","Bärentöter",1,800,50]]
