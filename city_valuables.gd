extends RefCounted

const Props := preload("res://prop_mesh.gd")
const MELEE := [&"knife", &"brass_knuckles"]
# Display name, stack, trunk footprint, rarity, description, average value.
const ITEMS := {
	&"safe_key":["Safe key",1,Vector2i.ONE,2,"Opens keyed safes around the county.",170],
	&"lockpick":["Lockpick",8,Vector2i.ONE,2,"A small lockpick.",170],
	&"knife":["Knife",1,Vector2i.ONE,2,"A melee weapon for slot 4.",170],
	&"brass_knuckles":["Brass knuckles",1,Vector2i.ONE,2,"A melee weapon for slot 4.",170],
	&"antique_clock":["Mantel clock",1,Vector2i(2,2),3,"A heavy collectible clock. Requires both hands.",225],
	&"gold_watch":["Goldene Armbanduhr",1,Vector2i.ONE,3,"Elegante Herrenuhr mit goldenem Gehäuse, weißem Zifferblatt und braunem Lederarmband, leicht glänzend",2500],
	&"jewelry_box":["Schmuckkästchen",1,Vector2i.ONE,2,"Kleine Holzschatulle mit Samtinnenfutter, Messingverschluss, halb offen mit Ketten und Ringen",800],
	&"pearl_necklace":["Perlenkette",1,Vector2i.ONE,3,"Doppelreihige weiße Perlenkette mit silbernem Verschluss, cremig schimmernd",1800],
	&"laptop":["Laptop",1,Vector2i(2,1),2,"Silberner flacher Laptop, zugeklappt, mit leichten Gebrauchsspuren und Ladekabel",1200],
	&"game_console":["Spielekonsole",1,Vector2i(2,1),1,"Weiße moderne Konsole mit Controller, Kabel lose daneben",450],
	&"silver_cutlery":["Silberbesteck-Set",1,Vector2i(2,1),2,"Flacher Holzkasten mit blankem Silberbesteck in Samtfächern",1100],
	&"television":["Flachbild-Fernseher 55\"",1,Vector2i(2,2),1,"Schwarzer dünner Fernseher mit Standfuß, Bildschirm spiegelt leicht",600],
	&"wall_safe":["Wandtresor (klein)",1,Vector2i(2,2),4,"Grauer schwerer Stahlwürfel mit Drehschloss, Kratzer an den Kanten, wirkt sehr massiv",6000],
	&"police_badge":["Dienstmarke",1,Vector2i.ONE,2,"Silbernes Wappenabzeichen mit Prägung, an kleinem Lederclip",400],
	&"evidence_usb":["Beweismittel-USB-Stick",1,Vector2i.ONE,3,"Schwarzer Stick in durchsichtigem Beweisbeutel mit rotem Siegel und Etikett",3000],
	&"radio_handset":["Funkgerät",1,Vector2i.ONE,1,"Schwarzes Handfunkgerät mit kurzer Antenne und Clip",250],
	&"locked_dossier":["Gesperrte Aktenmappe",1,Vector2i(2,1),3,"Dunkelblaue Mappe mit Zahlenschloss, Stempel \"VERTRAULICH\"",2800],
	&"bodycam_dock":["Bodycam-Dockingstation",1,Vector2i(2,1),2,"Graue Ladeschale mit drei Kameras, grüne LEDs leuchten",900],
	&"police_armor":["Schutzweste (Einsatz)",1,Vector2i(2,2),3,"Schwarze schwere Weste mit Klettstreifen und Taschen, Aufschrift \"POLIZEI\"",1500],
	&"torque_wrench":["Präzisions-Drehmomentschlüssel",1,Vector2i.ONE,2,"Chromglänzender Schlüssel mit Skala und rotem Griff",350],
	&"luxury_car_key":["Autoschlüssel (Luxusmarke)",1,Vector2i.ONE,3,"Schwarzer Funkschlüssel mit Chromlogo und kleinem Lederanhänger",2000],
	&"drill_set":["Akkuschrauber-Set",1,Vector2i(2,1),1,"Roter Koffer, geöffnet, Bohrer und zwei Akkus in Schaumstoff",400],
	&"catalytic_converter":["Katalysator",1,Vector2i(2,1),2,"Metallisches, rauchgeschwärztes Auspuffteil mit Wabenstruktur sichtbar",700],
	&"chainsaw":["Kettensäge",1,Vector2i(2,2),2,"Orange-graue Benzinkettensäge mit scharfer Kette, ölverschmiert",550],
	&"sport_engine":["Motorblock (Sportwagen)",1,Vector2i(2,2),4,"Polierter Aluminiummotor mit Kabeln und Kolbenköpfen, noch leicht ölig",8500],
	&"medical_case":["Medikamentenkoffer",1,Vector2i.ONE,3,"Kleiner weißer Koffer mit rotem Kreuz, innen Ampullen in Schaumstoff",2200],
	&"surgery_set":["Chirurgie-Instrumentenset",1,Vector2i(2,1),2,"Edelstahltablett mit Skalpellen, Klemmen und Scheren, steril verpackt",1300],
	&"ultrasound":["Tragbares Ultraschallgerät",1,Vector2i(2,1),4,"Handliches Gerät mit kleinem Display und Schallkopf an Kabel",5500],
	&"defibrillator":["Defibrillator",1,Vector2i(2,1),3,"Gelber Koffer mit zwei Elektroden und grünem Bildschirm",2400],
	&"blood_cooler":["Seltene Blutprobe (Kühlbox)",1,Vector2i.ONE,5,"Silberne Kühlbox mit Frostbeschlag, innen leuchtend rote Röhrchen mit Etikett",15000],
	&"microscope":["Mikroskop (Hochleistung)",1,Vector2i(2,2),3,"Weißes Labormikroskop mit mehreren Objektiven und Metallfuß",3200],
	&"diamond_ring":["Diamantring",1,Vector2i.ONE,4,"Platinring mit großem, klarem Diamanten, funkelt stark",9000],
	&"gold_ingot":["Goldbarren (1 kg)",1,Vector2i.ONE,4,"Schwerer, matt glänzender Barren mit Prägung und Seriennummer",7500],
	&"ruby_necklace":["Rubin-Collier",1,Vector2i.ONE,5,"Goldkette mit tiefroten Rubinen, funkelt im Licht",18000],
	&"cash_bundle":["Geldbündel (Banknoten)",1,Vector2i.ONE,1,"Dicke Rolle gebündelter Scheine mit Papierband",1000],
	&"deposit_box":["Schließfach-Kassette",1,Vector2i(2,1),3,"Graue Metallbox mit Nummer, Schlösser teils aufgebrochen",4500],
	&"coin_album":["Münzsammlung (Album)",1,Vector2i(2,1),3,"Ledergebundenes Album mit alten Silber- und Goldmünzen unter Folie",3800],
	&"briefcase":["Geldkoffer (Banktransport)",1,Vector2i(2,2),5,"Silberner Aluminiumkoffer mit zwei Zahlenschlössern, innen Banknotenpakete",25000],
	&"antique_coin":["Antike Goldmünze",1,Vector2i.ONE,4,"Dicke, abgenutzte Goldmünze mit Kaiserprofil, in kleiner Glashülle",6500],
	&"ming_vase":["Ming-Vase (klein)",1,Vector2i(2,1),5,"Blau-weiße Porzellanvase mit Drachenmotiv, zerbrechlich wirkend",30000],
	&"scarab_amulet":["Ägyptisches Amulett",1,Vector2i.ONE,4,"Skarabäus aus blauem Stein mit Goldfassung und Hieroglyphen",8000],
	&"small_painting":["Gemälde (klein, gerahmt)",1,Vector2i(2,1),4,"Impressionistische Landschaft im goldenen Rahmen, dicke Farbstruktur",12000],
	&"bronze_statue":["Bronzestatue",1,Vector2i(2,2),3,"Schwere dunkle Statue einer Figur auf Marmorsockel",4200],
	&"painting":["Großes Ölgemälde",1,Vector2i(2,2),5,"Riesiges Gemälde in verziertem Rahmen, Schutzfolie halb abgezogen",40000],
	&"casino_chips":["Casino-Chips (Stapel)",1,Vector2i.ONE,2,"Gestapelte schwarze und goldene Chips mit Rand-Muster",1500],
	&"aged_whisky":["Luxus-Whisky (alt)",1,Vector2i.ONE,3,"Eckige Kristallflasche mit bernsteinfarbenem Inhalt, Korken, altes Etikett",3500],
	&"hotel_safe":["Hotel-Safe-Inhalt",1,Vector2i(2,1),3,"Kleiner schwarzer Metallkasten mit Tastenfeld, innen Dokumente und Schmuck",3000],
	&"server_drives":["Server-Festplatten (Firmendaten)",1,Vector2i(2,1),4,"Zwei schwarze Festplattenschubladen mit Etikett \"CONFIDENTIAL\"",7000],
	&"roulette_wheel":["Roulette-Rad",1,Vector2i(2,2),2,"Hölzernes Roulette-Rad mit rot-schwarzen Feldern und Metallkugel",1800],
	&"cigarette_carton":["Zigarettenkarton",1,Vector2i.ONE,1,"Weißer Karton mit zehn Päckchen, Preisschild",300],
	&"till_drawer":["Kasse-Schublade",1,Vector2i(2,1),1,"Metallschublade mit Scheinfächern und Münzen, leicht verbogen",600],
	&"collector_card":["Seltene Sammelkarte",1,Vector2i.ONE,4,"Holografische Karte im Hartplastikschutz, schimmert in Regenbogenfarben",10000],
	&"vintage_guitar":["Vintage-Gitarre (E-Gitarre)",1,Vector2i(2,2),3,"Sunburst-Gitarre mit Chromteilen und Gebrauchsspuren, abgenutzter Lack",5000],
	&"electric_bike":["Elektro-Fahrrad",1,Vector2i(2,2),2,"Schwarzes E-Bike mit dickem Akku am Rahmen",1600],
	&"grow_box":["Cannabis-Vorratsbox (Growshop)",1,Vector2i(2,1),2,"Schwarze Box mit Luftlöchern, innen getrocknete Pflanzen in Tütchen",1200]
}

static func bulky(id: StringName) -> bool:
	return ITEMS.has(id) and ITEMS[id][2].y>=2

static func model(root: Node3D,id: StringName) -> void:
	var brass := Props.material("#cfa65b",0.55)
	var dark := Props.material("#392e2b")
	match id:
		&"lockpick":
			Props.box(root,Vector3(0.125,0.015,0.017),Vector3.ZERO,brass)
			Props.box(root,Vector3(0.08,0.006,0.008),Vector3.RIGHT*0.095,dark)
		&"knife":
			Props.box(root,Vector3(0.038,0.035,0.115),Vector3.ZERO,dark)
			Props.box(root,Vector3(0.027,0.011,0.145),Vector3.FORWARD*0.12,Props.material("#9da9ad",0.7))
		&"brass_knuckles":
			Props.box(root,Vector3(0.117,0.025,0.038),Vector3.ZERO,brass)
			for i in 4:
				Props.box(root,Vector3(0.016,0.027,0.045),Vector3(-0.049+i*0.032,0,-0.025),brass)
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
		_:
			preload("res://heist_loot_models.gd").build(root,id)
