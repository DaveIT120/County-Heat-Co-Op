extends RefCounted

const Props := preload("res://prop_mesh.gd")
const DRINK_CASES := {
	&"wine_case":["ROTWEIN","#7c253f","#442338"],
	&"whisky_case":["WHISKY","#a35526","#9b5722"],
	&"champagne_case":["CHAMPAGNER","#285343","#214334"]
}
const Arms := preload("res://melee_arms.gd")
const MELEE := [&"knife", &"combat_knife", &"katanas", &"brass_knuckles", &"flashlight", &"baton", &"bat", &"crowbar", &"hammer", &"hatchet", &"machete", &"katana", &"spy_watch", &"sledge", &"cleaver", &"pan", &"prod", &"pitchfork"]
# Display name, stack, trunk footprint, rarity, description, average value.
const ITEMS := {
	&"bandage":["Verband",5,Vector2i.ONE,1,"Heilt einen gebrochenen Knochen und 30 Gesundheit.",15],
	&"first_aid":["Erste-Hilfe-Kasten",3,Vector2i.ONE,3,"Heilt alle Brüche, die ganze Gesundheit und näht sogar einen Arm wieder an.",60],
	&"stim_speed":["Stim: Renner",4,Vector2i.ONE,2,"25 Sekunden lang deutlich schneller auf den Beinen.",45],
	&"stim_health":["Stim: Lebenssaft",4,Vector2i.ONE,2,"Sofort 60 Gesundheit, auch über 100 hinaus.",60],
	&"stim_regen":["Stim: Nachtschwester",4,Vector2i.ONE,2,"Heilt 24 Sekunden lang nach und nach.",50],
	&"stim_revive":["Stim: Weckruf",3,Vector2i.ONE,3,"Holt einen gefallenen Mitspieler an Ort und Stelle zurück und hebt Leute am Boden sofort auf.",140],
	&"stim_second":["Stim: Zweite Luft",3,Vector2i.ONE,4,"Fängt 90 Sekunden lang einen tödlichen Treffer ab.",170],
	&"stim_tough":["Stim: Dickhaut",4,Vector2i.ONE,3,"22 Sekunden lang 40 % weniger Schaden.",70],
	&"stim_power":["Stim: Faustkeil",4,Vector2i.ONE,2,"35 Sekunden lang schlägst du fast doppelt so hart zu.",55],
	&"stim_aim":["Stim: Ruhige Hand",4,Vector2i.ONE,3,"35 Sekunden lang kaum Streuung und Rückstoß.",65],
	&"stim_reload":["Stim: Flinke Finger",4,Vector2i.ONE,2,"40 Sekunden lang viel schneller nachladen.",50],
	&"stim_quiet":["Stim: Samtpfote",4,Vector2i.ONE,3,"45 Sekunden lang hört niemand deine Schritte.",70],
	&"stim_sense":["Stim: Spürnase",4,Vector2i.ONE,3,"25 Sekunden lang siehst du Leute in der Nähe durch Wände.",80],
	&"stim_jump":["Stim: Sprungfeder",4,Vector2i.ONE,2,"30 Sekunden lang höher springen und ohne Schaden landen.",40],
	&"stim_pain":["Stim: Schmerzfrei",4,Vector2i.ONE,1,"60 Sekunden lang stören dich Knochenbrüche nicht.",40],
	&"stim_team":["Stim: Runde Kraft",3,Vector2i.ONE,3,"60 Gesundheit für dich und alle Mitspieler in zehn Metern.",100],
	&"stim_sober":["Stim: Katerkiller",4,Vector2i.ONE,1,"Macht auf der Stelle nüchtern.",20],
	&"stim_full":["Stim: Volle Ladung",2,Vector2i.ONE,5,"15 Sekunden Renner, Dickhaut, Faustkeil und Nachtschwester auf einmal.",300],
	&"boltcutter":["Bolzenschneider",1,Vector2i(2,1),1,"Öffnet markierte Stellen am Militärzaun.",130],
	&"island_sample":["Hawaii-Stoffmuster",1,Vector2i.ONE,2,"Beim Schwarzmarkt-Händler für den Kleidungskatalog abgeben.",0],
	&"tailor_sample":["Muster des Schneiders",1,Vector2i.ONE,3,"Beim Schwarzmarkt-Händler für den Kleidungskatalog abgeben.",0],
	&"blunt":["Blunt",1,Vector2i.ONE,1,"Kann im Inventar angezündet werden.",30],
	&"weed":["Cannabis",1,Vector2i.ONE,2,"Versiegelter Beutel.",180],
	&"lsd":["LSD",1,Vector2i.ONE,3,"Verpacktes Sammlerstück aus dem Versteck.",300],
	&"meth":["Methamphetamin",1,Vector2i.ONE,3,"Versiegelte Packung.",380],
	&"coke":["Kokain",1,Vector2i.ONE,4,"Versiegeltes Paket.",550],
	&"safe_key":["Tresorschlüssel",1,Vector2i.ONE,2,"Öffnet Tresore mit Schlüsselschloss.",10],
	&"lockpick":["Dietrich",8,Vector2i.ONE,2,"Kleiner Dietrich für Schlösser aller Art.",15],
	&"knife":["Messer",1,Vector2i.ONE,2,"Nahkampfwaffe für Slot 4.",35],
	&"flashlight":["Taschenlampe",1,Vector2i.ONE,1,"Schwere Metalllampe für Slot 4. Leuchtet und schlägt zu.",30],
	&"brass_knuckles":["Schlagring",1,Vector2i.ONE,2,"Nahkampfwaffe für Slot 4. Sitzt an beiden Händen und macht jeden Schlag härter.",25],
	&"baton":["Schlagstock",1,Vector2i.ONE,2,"Nahkampfwaffe für Slot 4. Schnell, bringt Gegner aus der Balance.",45],
	&"bat":["Baseballschläger",1,Vector2i(2,1),2,"Nahkampfwaffe für Slot 4. Langsam, aber ein Haken damit haut fast jeden um.",55],
	&"crowbar":["Brechstange",1,Vector2i(2,1),1,"Nahkampfwaffe für Slot 4. Schwer und hart, gut von oben.",40],
	&"hammer":["Hammer",1,Vector2i.ONE,1,"Nahkampfwaffe für Slot 4. Kurze Reichweite, von oben verheerend.",25],
	&"hatchet":["Beil",1,Vector2i.ONE,3,"Nahkampfwaffe für Slot 4. Klinge, von oben am stärksten.",70],
	&"machete":["Machete",1,Vector2i(2,1),3,"Nahkampfwaffe für Slot 4. Lange Klinge, stark beim Haken.",95],
	&"katana":["Katana",1,Vector2i(2,1),5,"Nahkampfwaffe für Slot 4. Die schärfste Klinge im Landkreis, mit großer Reichweite.",900],
	&"katanas":["Doppel-Katanas",1,Vector2i(2,1),5,"Nahkampfwaffe für Slot 4. Eine Klinge in jeder Hand: schneller als eine allein, die zweite schneidet hinterher.",1900],
	&"combat_knife":["Kampfmesser",1,Vector2i.ONE,4,"Nahkampfwaffe für Slot 4. Militärklinge, sehr schnell. Wer getroffen wird, blutet weiter.",160],
	&"sledge":["Vorschlaghammer",1,Vector2i(2,1),3,"Nahkampfwaffe für Slot 4. Langsam und schwer, schlägt die halbe Deckung einfach weg.",120],
	&"cleaver":["Hackebeil",1,Vector2i.ONE,3,"Nahkampfwaffe für Slot 4. Wer getroffen wird, blutet weiter und verliert nach und nach Kraft.",85],
	&"pan":["Bratpfanne",1,Vector2i.ONE,2,"Nahkampfwaffe für Slot 4. Blocken kostet damit nichts und bringt den Gegner jedes Mal ins Wanken. Gong!",40],
	&"prod":["Viehtreiber",1,Vector2i(2,1),4,"Nahkampfwaffe für Slot 4. Der Stromschlag geht auch durch die Deckung und lässt den Gegner zucken.",260],
	&"pitchfork":["Mistgabel",1,Vector2i(2,1),2,"Nahkampfwaffe für Slot 4. Die größte Reichweite von allen, am stärksten gerade nach vorn.",35],
	&"spy_watch":["Laseruhr",1,Vector2i.ONE,5,"Nahkampfwaffe für Slot 4.",0],
	&"antique_clock":["Kaminuhr",1,Vector2i(2,2),3,"Schwere Sammleruhr. Braucht beide Hände.",125],
	&"gold_watch":["Goldene Armbanduhr",1,Vector2i.ONE,3,"Elegante Herrenuhr mit goldenem Gehäuse, weißem Zifferblatt und braunem Lederarmband, leicht glänzend",650],
	&"jewelry_box":["Schmuckkästchen",1,Vector2i.ONE,2,"Kleine Holzschatulle mit Samtinnenfutter, Messingverschluss, halb offen mit Ketten und Ringen",180],
	&"pearl_necklace":["Perlenkette",1,Vector2i.ONE,3,"Doppelreihige weiße Perlenkette mit silbernem Verschluss, cremig schimmernd",320],
	&"laptop":["Laptop",1,Vector2i(2,1),2,"Silberner flacher Laptop, zugeklappt, mit leichten Gebrauchsspuren und Ladekabel",450],
	&"game_console":["Spielekonsole",1,Vector2i(2,1),1,"Weiße moderne Konsole mit Controller, Kabel lose daneben",500],
	&"silver_cutlery":["Silberbesteck-Set",1,Vector2i(2,1),2,"Flacher Holzkasten mit blankem Silberbesteck in Samtfächern",220],
	&"television":["Flachbild-Fernseher 55\"",1,Vector2i(2,2),1,"Schwarzer dünner Fernseher mit Standfuß, Bildschirm spiegelt leicht",300],
	&"wall_safe":["Wandtresor (klein)",1,Vector2i(2,2),4,"Grauer schwerer Stahlwürfel mit Drehschloss, Kratzer an den Kanten, wirkt sehr massiv",375],
	&"police_badge":["Dienstmarke",1,Vector2i.ONE,2,"Silbernes Wappenabzeichen mit Prägung, an kleinem Lederclip",35],
	&"evidence_usb":["Beweismittel-USB-Stick",1,Vector2i.ONE,3,"Schwarzer Stick in durchsichtigem Beweisbeutel mit rotem Siegel und Etikett",180],
	&"radio_handset":["Funkgerät",1,Vector2i.ONE,1,"Schwarzes Handfunkgerät mit kurzer Antenne und Clip",125],
	&"locked_dossier":["Gesperrte Aktenmappe",1,Vector2i(2,1),3,"Dunkelblaue Mappe mit Zahlenschloss, Stempel \"VERTRAULICH\"",140],
	&"bodycam_dock":["Bodycam-Dockingstation",1,Vector2i(2,1),2,"Graue Ladeschale mit drei Kameras, grüne LEDs leuchten",260],
	&"police_armor":["Schutzweste (Einsatz)",1,Vector2i(2,2),3,"Schwarze schwere Weste mit Klettstreifen und Taschen, Aufschrift \"POLIZEI\"",325],
	&"torque_wrench":["Präzisions-Drehmomentschlüssel",1,Vector2i.ONE,2,"Chromglänzender Schlüssel mit Skala und rotem Griff",95],
	&"luxury_car_key":["Autoschlüssel (Luxusmarke)",1,Vector2i.ONE,3,"Schwarzer Funkschlüssel mit Chromlogo und kleinem Lederanhänger",200],
	&"drill_set":["Akkuschrauber-Set",1,Vector2i(2,1),1,"Roter Koffer, geöffnet, Bohrer und zwei Akkus in Schaumstoff",135],
	&"catalytic_converter":["Katalysator",1,Vector2i(2,1),2,"Metallisches, rauchgeschwärztes Auspuffteil mit Wabenstruktur sichtbar",195],
	&"chainsaw":["Kettensäge",1,Vector2i(2,2),2,"Orange-graue Benzinkettensäge mit scharfer Kette, ölverschmiert",210],
	&"sport_engine":["Motorblock (Sportwagen)",1,Vector2i(2,2),4,"Polierter Aluminiummotor mit Kabeln und Kolbenköpfen, noch leicht ölig",2200],
	&"medical_case":["Medikamentenkoffer",1,Vector2i.ONE,3,"Kleiner weißer Koffer mit rotem Kreuz, innen Ampullen in Schaumstoff",210],
	&"surgery_set":["Chirurgie-Instrumentenset",1,Vector2i(2,1),2,"Edelstahltablett mit Skalpellen, Klemmen und Scheren, steril verpackt",350],
	&"ultrasound":["Tragbares Ultraschallgerät",1,Vector2i(2,1),4,"Handliches Gerät mit kleinem Display und Schallkopf an Kabel",1300],
	&"defibrillator":["Defibrillator",1,Vector2i(2,1),3,"Gelber Koffer mit zwei Elektroden und grünem Bildschirm",850],
	&"blood_cooler":["Seltene Blutprobe (Kühlbox)",1,Vector2i.ONE,5,"Silberne Kühlbox mit Frostbeschlag, innen leuchtend rote Röhrchen mit Etikett",950],
	&"microscope":["Mikroskop (Hochleistung)",1,Vector2i(2,2),3,"Weißes Labormikroskop mit mehreren Objektiven und Metallfuß",950],
	&"diamond_ring":["Diamantring",1,Vector2i.ONE,4,"Platinring mit großem, klarem Diamanten, funkelt stark",1250],
	&"gold_ingot":["Kleiner Goldbarren (10 g)",1,Vector2i.ONE,4,"Kleiner geprägter Goldbarren mit Seriennummer",900],
	&"ruby_necklace":["Rubin-Collier",1,Vector2i.ONE,5,"Goldkette mit tiefroten Rubinen, funkelt im Licht",1950],
	&"cash_bundle":["Geldbündel (Banknoten)",1,Vector2i.ONE,1,"Dicke Rolle gebündelter Scheine mit Papierband",250],
	&"deposit_box":["Schließfach-Kassette",1,Vector2i(2,1),3,"Graue Metallbox mit Nummer, Schlösser teils aufgebrochen",700],
	&"coin_album":["Münzsammlung (Album)",1,Vector2i(2,1),3,"Ledergebundenes Album mit alten Silber- und Goldmünzen unter Folie",230],
	&"briefcase":["Geldkoffer (Banktransport)",1,Vector2i(2,2),5,"Silberner Aluminiumkoffer mit zwei Zahlenschlössern, innen Banknotenpakete",4500],
	&"antique_coin":["Antike Goldmünze",1,Vector2i.ONE,4,"Dicke, abgenutzte Goldmünze mit Kaiserprofil, in kleiner Glashülle",450],
	&"ming_vase":["Porzellanvase im Ming-Stil",1,Vector2i(2,1),5,"Blau-weiße Porzellanvase mit Drachenmotiv, zerbrechlich wirkend",850],
	&"scarab_amulet":["Ägyptisches Amulett",1,Vector2i.ONE,4,"Skarabäus aus blauem Stein mit Goldfassung und Hieroglyphen",340],
	&"small_painting":["Gemälde (klein, gerahmt)",1,Vector2i(2,1),4,"Impressionistische Landschaft im goldenen Rahmen, dicke Farbstruktur",240],
	&"bronze_statue":["Bronzestatue",1,Vector2i(2,2),3,"Schwere dunkle Statue einer Figur auf Marmorsockel",410],
	&"painting":["Großes Ölgemälde",1,Vector2i(2,2),5,"Riesiges Gemälde in verziertem Rahmen, Schutzfolie halb abgezogen",1100],
	&"wine_case":["Kiste Rotwein",1,Vector2i(2,2),2,"Sechs Flaschen Rotwein aus dem Casino.",180],
	&"whisky_case":["Kiste Whisky",1,Vector2i(2,2),3,"Sechs Flaschen gereifter Whisky aus der Gold Room Bar.",560],
	&"champagne_case":["Kiste Champagner",1,Vector2i(2,2),5,"Sechs Flaschen Jahrgangschampagner aus dem Casino.",1450],
	&"casino_chips":["Casino-Chips (Stapel)",1,Vector2i.ONE,2,"Gestapelte schwarze und goldene Chips mit Rand-Muster",400],
	&"aged_whisky":["Luxus-Whisky (alt)",1,Vector2i.ONE,3,"Eckige Kristallflasche mit bernsteinfarbenem Inhalt, Korken, altes Etikett",230],
	&"hotel_safe":["Hotel-Safe-Inhalt",1,Vector2i(2,1),3,"Kleiner schwarzer Metallkasten mit Tastenfeld, innen Dokumente und Schmuck",500],
	&"server_drives":["Server-Festplatten (Firmendaten)",1,Vector2i(2,1),4,"Zwei schwarze Festplattenschubladen mit Etikett \"CONFIDENTIAL\"",750],
	&"roulette_wheel":["Roulette-Rad",1,Vector2i(2,2),2,"Hölzernes Roulette-Rad mit rot-schwarzen Feldern und Metallkugel",550],
	&"cigarette_carton":["Zigarettenkarton",1,Vector2i.ONE,1,"Weißer Karton mit zehn Päckchen, Preisschild",65],
	&"till_drawer":["Kasse-Schublade",1,Vector2i(2,1),1,"Metallschublade mit Scheinfächern und Münzen, leicht verbogen",150],
	&"collector_card":["Seltene Sammelkarte",1,Vector2i.ONE,4,"Holografische Karte im Hartplastikschutz, schimmert in Regenbogenfarben",180],
	&"vintage_guitar":["Vintage-Gitarre (E-Gitarre)",1,Vector2i(2,2),3,"Sunburst-Gitarre mit Chromteilen und Gebrauchsspuren, abgenutzter Lack",720],
	&"electric_bike":["Elektro-Fahrrad",1,Vector2i(2,2),2,"Schwarzes E-Bike mit dickem Akku am Rahmen",950],
	&"grow_box":["Cannabis-Vorratsbox (Growshop)",1,Vector2i(2,1),2,"Schwarze Box mit Luftlöchern, innen getrocknete Pflanzen in Tütchen",450],
	&"card_2":["Ausweis Stufe 2",1,Vector2i.ONE,2,"Öffnet Türen der Stufe 2 in der Anlage, auch die Checkpoints.",60],
	&"card_3":["Ausweis Stufe 3",1,Vector2i.ONE,3,"Öffnet Türen bis Stufe 3 und den Aufzug zu Gate A.",140],
	&"card_4":["Ausweis Stufe 4",1,Vector2i.ONE,4,"Öffnet Türen bis Stufe 4 und macht den Sprengkopf scharf.",320],
	&"card_5":["O5-Ausweis",1,Vector2i.ONE,5,"Öffnet alles. Es gibt dreizehn Stück davon.",6500],
	&"relic_dose":["Dose ohne Boden",1,Vector2i.ONE,3,"Man kann hineingreifen, so tief man will. Sollte man nicht.",1400],
	&"relic_wuerfel":["Ehrlicher Würfel",1,Vector2i.ONE,3,"Sechs Seiten, sechs Sechsen. Trotzdem verliert man.",1700],
	&"relic_uhr":["Uhr ohne Zeiger",1,Vector2i.ONE,3,"Tickt lauter, je weniger Zeit du hast.",2100],
	&"relic_auge":["Wachsames Auge",1,Vector2i.ONE,4,"Schwimmt im Glas und schaut immer dorthin, wo gerade etwas passiert.",3800],
	&"relic_kiefer":["Sprechender Kiefer",1,Vector2i.ONE,4,"Flüstert nachts Kontonummern. Falsche.",4300],
	&"relic_buch":["Buch deines Lebens",1,Vector2i(2,1),5,"Alles steht schon drin. Die letzten Seiten kleben zusammen.",9500],
	&"relic_herz":["Herz der Anlage",1,Vector2i.ONE,5,"Schlägt noch. Langsamer, wenn du Angst hast.",26000]
}

static func bulky(id: StringName) -> bool:
	return id in [&"basketball",&"loot_bag"] or (ITEMS.has(id) and ITEMS[id][2].y>=2)

static func _drink_case(root: Node3D, id: StringName) -> void:
	var style: Array = DRINK_CASES[id]
	var oak := Props.material("#97623e")
	var dark := Props.material("#523527")
	var gold := Props.material("#deb567",0.45)
	var glass := Props.material(style[2],0.2,0.22)
	Props.box(root,Vector3(0.66,0.32,0.44),Vector3(0,-0.02,0),oak)
	for y in [-0.15,0.115]:
		Props.box(root,Vector3(0.68,0.045,0.46),Vector3(0,y,0),dark)
	for side in [-1,1]:
		Props.box(root,Vector3(0.024,0.085,0.17),Vector3(side*0.33,0,0),dark)
		Props.box(root,Vector3(0.048,0.32,0.46),Vector3(side*0.265,-0.02,0),gold)
	Props.box(root,Vector3(0.44,0.16,0.015),Vector3(0,-0.016,0.226),Props.material(style[1]))
	var label := Label3D.new()
	label.text = style[0]
	label.font_size = 40
	label.pixel_size = 0.0012
	label.modulate = Color("#ffedc5")
	label.position = Vector3(0,-0.016,0.236)
	label.visibility_range_end = 12
	root.add_child(label)
	for x in [-0.19,0.0,0.19]:
		for z in [-0.1,0.1]:
			Props.taper(root,0.034,0.075,0.075,1,Vector3(x,0.17,z),glass)
			Props.cylinder(root,0.034,0.105,Vector3(x,0.25,z),glass)
			Props.cylinder(root,0.038,0.049,Vector3(x,0.295,z),gold if id==&"champagne_case" else dark)


static func model(root: Node3D,id: StringName) -> void:
	if DRINK_CASES.has(id):
		_drink_case(root,id)
		return
	if load("res://outfit_catalog.gd").item(id).has("slot"):
		load("res://item_models.gd").build(root,id)
		return
	var brass := Props.material("#cfa65b",0.55)
	var dark := Props.material("#392e2b")
	match id:
		&"bandage":
			var roll := Props.cylinder(root,0.050,0.075,Vector3.ZERO,Props.material("#ece7da"))
			roll.rotation.x = PI*0.5
			Props.box(root,Vector3(0.055,0.006,0.075),Vector3(0.045,-0.047,0),Props.material("#ece7da"))
			for bar in [Vector3(0.036,0.012,0.004),Vector3(0.012,0.036,0.004)]:
				Props.box(root,bar,Vector3(0,0,0.039),Props.material("#c9302c"))
		&"stim_speed",&"stim_health",&"stim_regen",&"stim_revive",&"stim_second",&"stim_tough",&"stim_power",&"stim_aim",&"stim_reload",&"stim_quiet",&"stim_sense",&"stim_jump",&"stim_pain",&"stim_team",&"stim_sober",&"stim_full":
			var juice := Props.material(load("res://stims.gd").STIMS[id][2],0.1,0.3)
			var shell := Props.material("#dfe6e8",0.1,0.35)
			for part: Array in [[0.021,0.085,0.0,juice],[0.024,0.012,0.046,shell],[0.024,0.012,-0.046,shell],[0.009,0.050,0.075,dark],[0.020,0.008,0.102,dark],[0.0035,0.050,-0.075,brass]]:
				var piece := Props.cylinder(root,part[0],part[1],Vector3(0,0,part[2]),part[3])
				piece.rotation.x = PI*0.5
			Props.box(root,Vector3(0.062,0.008,0.010),Vector3(0,0,0.053),shell)
		&"first_aid":
			Props.box(root,Vector3(0.26,0.17,0.10),Vector3.ZERO,Props.material("#c9302c"))
			Props.box(root,Vector3(0.09,0.020,0.025),Vector3(0,0.098,0),dark)
			for bar in [Vector3(0.095,0.030,0.004),Vector3(0.030,0.095,0.004)]:
				Props.box(root,bar,Vector3(0,0,0.052),Props.material("#f2efe8"))
		&"island_sample",&"tailor_sample":
			Props.box(root,Vector3(0.20,0.05,0.15),Vector3.ZERO,Props.material("#9b3568" if id==&"island_sample" else "#333c5a"))
		&"blunt":
			var roll := Props.cylinder(root,0.013,0.126,Vector3.ZERO,Props.material("#76543d"))
			roll.rotation.x = PI*0.5
			Props.ellipsoid(root,Vector3(0.010,0.010,0.006),Vector3.FORWARD*0.063,dark)
		&"weed", &"lsd", &"meth", &"coke":
			var tint: String = {"weed":"#4d653b","lsd":"#a27abc","meth":"#80cad3","coke":"#e7e2d7"}[String(id)]
			Props.box(root,Vector3(0.18,0.07,0.13),Vector3.ZERO,Props.material(tint))
			Props.box(root,Vector3(0.03,0.073,0.133),Vector3.ZERO,dark)
		&"boltcutter":
			var grip := Props.material("#a74034")
			for side in [-1,1]:
				var arm := Props.box(root,Vector3(0.034,0.038,0.43),Vector3(side*0.056,0,0.10),dark)
				arm.rotation.y = side*0.18
				Props.box(arm,Vector3(0.048,0.052,0.13),Vector3.BACK*0.13,grip)
				var jaw := Props.box(root,Vector3(0.05,0.055,0.14),Vector3(side*0.033,0,-0.16),brass)
				jaw.rotation.y = -side*0.21
		&"lockpick":
			Props.box(root,Vector3(0.125,0.015,0.017),Vector3.ZERO,brass)
			Props.box(root,Vector3(0.08,0.006,0.008),Vector3.RIGHT*0.095,dark)
		&"knife":
			# Küchenmesser: genieteter Griff, Zwinge, breite Klinge mit Spitze.
			var steel := Props.material("#c3ccd0",0.75,0.28)
			Props.box(root,Vector3(0.022,0.034,0.120),Vector3(0,0,0.010),dark)
			Props.box(root,Vector3(0.024,0.042,0.018),Vector3(0,-0.003,0.073),dark)
			for i in 3:
				Props.box(root,Vector3(0.025,0.008,0.008),Vector3(0,0,-0.026+i*0.036),steel)
			Props.box(root,Vector3(0.026,0.044,0.014),Vector3(0,-0.003,-0.056),steel)
			Props.box(root,Vector3(0.007,0.052,0.130),Vector3(0,-0.008,-0.127),steel)
			var tip := PrismMesh.new()
			tip.left_to_right = 0.0
			tip.size = Vector3(0.052,0.090,0.007)
			var point := MeshInstance3D.new()
			point.mesh = tip
			point.material_override = steel
			point.transform = Transform3D(Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT),Vector3(0,-0.008,-0.237))
			root.add_child(point)
		&"flashlight":
			var tube := Props.cylinder(root,0.021,0.205,Vector3.ZERO,dark)
			tube.rotation.x = PI*0.5
			var head := Props.taper(root,0.036,0.023,0.062,1,Vector3(0,0,-0.128),dark)
			head.rotation.x = -PI*0.5
			var lens := Props.cylinder(root,0.032,0.005,Vector3(0,0,-0.160),Props.material("#eef4ff"))
			lens.rotation.x = PI*0.5
			Props.box(root,Vector3(0.010,0.006,0.024),Vector3(0,0.022,-0.045),brass)
		&"spy_watch":
			preload("res://melee_arms.gd").watch(root,Vector2(0.108,0.098))
		&"baton",&"bat",&"crowbar",&"hammer",&"hatchet",&"machete",&"katana",&"katanas",&"combat_knife",&"sledge",&"cleaver",&"pan",&"prod",&"pitchfork":
			Arms.model(root,id)
		&"brass_knuckles":
			# Vier Ringe über den Knöcheln, davor die Schlagkante.
			Props.box(root,Vector3(0.104,0.034,0.016),Vector3(0,0,-0.004),brass)
			for i in 4:
				var at := -0.039+i*0.026
				Props.box(root,Vector3(0.017,0.022,0.018),Vector3(at,0.002,-0.018),brass)
				Props.box(root,Vector3(0.022,0.008,0.040),Vector3(at,0.034,0.016),brass)
			for side in [-1,1]:
				Props.box(root,Vector3(0.008,0.040,0.044),Vector3(side*0.050,0.012,0.016),brass)
		&"painting":
			Props.box(root,Vector3(0.86,0.58,0.055),Vector3.ZERO,brass)
			Props.box(root,Vector3(0.79,0.51,0.065),Vector3.ZERO,Props.material("#82abb2"))
			Props.box(root,Vector3(0.79,0.18,0.07),Vector3.DOWN*0.16,Props.material("#456c63"))
			Props.ellipsoid(root,Vector3(0.076,0.076,0.009),Vector3(0.19,0.12,0.036),Props.material("#f2ce90"))
		&"briefcase":
			Props.box(root,Vector3(0.62,0.32,0.19),Vector3.ZERO,dark)
			Props.box(root,Vector3(0.22,0.035,0.06),Vector3.UP*0.22,brass)
			for side in [-1,1]:
				Props.box(root,Vector3(0.035,0.085,0.06),Vector3(side*0.095,0.18,0),brass)
				Props.box(root,Vector3(0.04,0.31,0.20),Vector3.RIGHT*side*0.2,brass)
		&"antique_clock":
			Props.box(root,Vector3(0.52,0.42,0.22),Vector3.ZERO,dark)
			Props.ellipsoid(root,Vector3(0.16,0.16,0.025),Vector3.BACK*0.11,brass)
			Props.box(root,Vector3(0.02,0.11,0.02),Vector3(0,0.047,0.14),dark)
			Props.box(root,Vector3(0.09,0.018,0.02),Vector3(0.04,0,0.14),dark)
		&"cash_bundle":
			Props.box(root,Vector3(0.16,0.07,0.085),Vector3.ZERO,Props.material("#7d9d75"))
			Props.box(root,Vector3(0.045,0.074,0.089),Vector3.ZERO,Props.material("#ded3b6"))
		&"safe_key":
			Props.box(root,Vector3(0.11,0.018,0.02),Vector3.ZERO,brass)
			Props.box(root,Vector3(0.032,0.018,0.05),Vector3.RIGHT*0.05,brass)
			Props.cylinder(root,0.03,0.019,Vector3.LEFT*0.06,brass)
		&"gold_watch":
			Props.box(root,Vector3(0.055,0.024,0.15),Vector3.ZERO,dark)
			Props.cylinder(root,0.043,0.04,Vector3.UP*0.01,brass)
		_ when str(id).begins_with("relic_") or str(id).begins_with("card_"):
			load("res://facility/relics.gd").model(root,id)
		_:
			preload("res://heist_loot_models.gd").build(root,id)
