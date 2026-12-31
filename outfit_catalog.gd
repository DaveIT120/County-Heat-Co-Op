extends RefCounted

const SLOTS := {&"shirt": "Oberteil", &"eyewear": "Brille", &"vest": "Schutzweste", &"headwear": "Kopfbedeckung", &"gloves": "Handschuhe", &"mask": "Maske", &"pants": "Hose", &"shoes": "Schuhe", &"watch": "Armbanduhr"}
const RAGS := {&"headwear":&"rag_beanie",&"shirt":&"rag_sweater",&"pants":&"rag_jeans"}
const STORE := {&"crew_tee":35,&"sunglasses":60,&"hawaiian_shirt":85,&"county_blazer":180,&"work_gloves":25,&"leather_gloves":90,&"white_mask":70,&"vespers_hat":0,
	&"grey_hoodie":75,&"leather_jacket":420,&"denim_jacket":160,&"track_jacket":140,&"white_shirt":70,&"flannel_shirt":85,&"navy_suit":380,&"dark_jeans":60,&"cargo_pants":85,&"suit_pants":120,&"white_pants":130,&"leather_pants":260,&"white_sneakers":80,&"black_boots":130,&"black_cap":30,&"beanie":35,&"bucket_hat":45,&"cowboy_hat":140,&"fedora":160,&"crown":300,&"aviators":120,&"heart_glasses":95,&"round_glasses":70,&"black_balaclava":60,&"red_bandana":25,&"heist_pig":150,&"heist_owl":240,&"heist_vault":520,&"heist_card":280,&"heist_robot":320,&"heist_shark":450,&"heist_harlequin":300,&"heist_pumpkin":180,&"heist_deer":560,&"heist_plague":900,&"light_vest":180,&"patrol_vest":420,&"heavy_vest":1200,&"dive_mask":140,&"air_tank":380,&"air_tank_twin":950,&"watch_cassio":45,&"watch_swotch":60,&"watch_diver":210,&"watch_classic":260}
## Nur Sammlerstücke müssen erst verdient werden, alles andere ist sofort im Laden.
const EARNED := [&"vespers_hat",&"white_mask",&"hawaiian_shirt",&"county_blazer"]
## Schnitt des Grundoutfits je Eintrag "style" im Charaktereditor.
const CUTS := [&"tee",&"long",&"suit",&"shirt"]
const PATTERNS := {&"island_sample":&"hawaiian_shirt",&"tailor_sample":&"county_blazer"}
const ITEMS := {
	&"white_tee":{"name":"Weißes T-Shirt","slot":&"shirt","color":"#e9e6dd","cut":&"tee","rarity":1,"old":&"crew_tee"},
	&"black_tee":{"name":"Schwarzes T-Shirt","slot":&"shirt","color":"#1d1e21","cut":&"tee","rarity":1,"old":&"crew_tee"},
	&"olive_tee":{"name":"Olivgrünes T-Shirt","slot":&"shirt","color":"#5b6440","cut":&"tee","rarity":1,"old":&"crew_tee"},
	&"grey_hoodie":{"name":"Hoodie","slot":&"shirt","color":"#7d8389","cut":&"long","rarity":1, "extra":&"hood"},
	&"black_hoodie":{"name":"Schwarzer Hoodie","slot":&"shirt","color":"#1b1c20","cut":&"long","rarity":1, "extra":&"hood","old":&"grey_hoodie"},
	&"pink_hoodie":{"name":"Pinker Hoodie „Nachtschicht“","slot":&"shirt","color":"#e0559a","cut":&"long","rarity":2, "extra":&"hood","old":&"grey_hoodie"},
	&"leather_jacket":{"name":"Lederjacke","slot":&"shirt","color":"#1c1a1b","cut":&"long","rarity":3, "extra":&"leather"},
	&"brown_leather_jacket":{"name":"Braune Fliegerjacke","slot":&"shirt","color":"#5a3a24","cut":&"long","rarity":3, "extra":&"leather","old":&"leather_jacket"},
	&"denim_jacket":{"name":"Jeansjacke","slot":&"shirt","color":"#3f5f86","cut":&"long","rarity":2, "extra":&"denim"},
	&"track_jacket":{"name":"Trainingsjacke „Plattenbau“","slot":&"shirt","color":"#1f3f7a","cut":&"long","rarity":2, "extra":&"track"},
	&"red_track_jacket":{"name":"Rote Trainingsjacke","slot":&"shirt","color":"#a3212b","cut":&"long","rarity":2, "extra":&"track","old":&"track_jacket"},
	&"white_shirt":{"name":"Hemd","slot":&"shirt","color":"#ece9e1","cut":&"shirt","rarity":1},
	&"flannel_shirt":{"name":"Holzfällerhemd","slot":&"shirt","color":"#8b2f2a","cut":&"shirt","rarity":2, "extra":&"flannel"},
	&"navy_suit":{"name":"Anzug","slot":&"shirt","color":"#1d2942","cut":&"suit","rarity":3},
	&"white_suit":{"name":"Weißer Anzug „Miami“","slot":&"shirt","color":"#e8e2d2","cut":&"suit","rarity":4,"old":&"navy_suit"},
	&"red_suit":{"name":"Weinroter Samtanzug","slot":&"shirt","color":"#5c1526","cut":&"suit","rarity":4,"old":&"navy_suit"},
	&"gold_suit":{"name":"Goldanzug „Bankkonto“","slot":&"shirt","color":"#c9a03a","cut":&"suit","rarity":5,"old":&"navy_suit"},
	&"dark_jeans":{"name":"Jeans","slot":&"pants","color":"#232c3b","rarity":1,"cloth":&"denim"},
	&"light_jeans":{"name":"Helle Jeans","slot":&"pants","color":"#7f9cc0","rarity":1,"cloth":&"denim","old":&"dark_jeans"},
	&"cargo_pants":{"name":"Cargohose","slot":&"pants","color":"#5f6244","rarity":1,"cloth":&"nylon"},
	&"camo_pants":{"name":"Tarnhose","slot":&"pants","color":"#4a5236","rarity":2,"cloth":&"nylon","old":&"cargo_pants"},
	&"suit_pants":{"name":"Anzughose","slot":&"pants","color":"#17181c","rarity":2,"cloth":&"wool"},
	&"track_pants":{"name":"Trainingshose","slot":&"pants","color":"#1f3f7a","rarity":2,"cloth":&"nylon","old":&"cargo_pants"},
	&"white_pants":{"name":"Leinenhose","slot":&"pants","color":"#e4dfd1","rarity":2,"cloth":&"cotton"},
	&"leather_pants":{"name":"Lederhose (nicht die bayerische)","slot":&"pants","color":"#1a1819","rarity":3,"cloth":&"leather"},
	&"white_sneakers":{"name":"Sneaker","slot":&"shoes","color":"#e9e7e1","rarity":1,"sole":"#d9d6cc"},
	&"red_sneakers":{"name":"Rote Sneaker","slot":&"shoes","color":"#b3262c","rarity":1,"sole":"#efece4","old":&"white_sneakers"},
	&"black_boots":{"name":"Stiefel","slot":&"shoes","color":"#1b1a19","rarity":1,"sole":"#111111","form":&"boot"},
	&"work_boots":{"name":"Arbeitsstiefel","slot":&"shoes","color":"#9a6a35","rarity":1,"sole":"#3a2a1c","form":&"boot","old":&"black_boots"},
	&"dress_shoes":{"name":"Lackschuhe","slot":&"shoes","color":"#0f0e10","rarity":3,"sole":"#1a1512","old":&"white_sneakers"},
	&"gold_sneakers":{"name":"Goldene Sneaker „Limitiert“","slot":&"shoes","color":"#d3a63a","rarity":4,"sole":"#f4efe2","old":&"white_sneakers"},
	&"black_cap":{"name":"Kappe","slot":&"headwear","color":"#1c1d21","rarity":1,"form":&"cap"},
	&"red_cap":{"name":"Rote Kappe","slot":&"headwear","color":"#b3262c","rarity":1,"form":&"cap","old":&"black_cap"},
	&"beanie":{"name":"Mütze","slot":&"headwear","color":"#5f666c","rarity":1,"form":&"beanie"},
	&"bucket_hat":{"name":"Anglerhut","slot":&"headwear","color":"#8a8458","rarity":1,"form":&"bucket"},
	&"cowboy_hat":{"name":"Cowboyhut","slot":&"headwear","color":"#8a5f35","rarity":3,"form":&"cowboy"},
	&"fedora":{"name":"Fedora","slot":&"headwear","color":"#2a2624","rarity":3,"form":&"fedora"},
	&"crown":{"name":"Pappkrone","slot":&"headwear","color":"#e2b93a","rarity":4,"form":&"crown"},
	&"aviators":{"name":"Pilotenbrille","slot":&"eyewear","color":"#c9a03a","rarity":2,"form":&"aviator"},
	&"heart_glasses":{"name":"Herzchenbrille","slot":&"eyewear","color":"#ff4f8f","rarity":2,"form":&"heart"},
	&"round_glasses":{"name":"Runde Brille","slot":&"eyewear","color":"#2a2a2c","rarity":1,"form":&"round"},
	&"black_balaclava":{"name":"Vollmaske","slot":&"mask","color":"#17181b","rarity":1,"full":true},
	&"red_bandana":{"name":"Halstuch","slot":&"mask","color":"#a3212b","rarity":1},
	&"skull_mask":{"name":"Totenkopfmaske","slot":&"mask","color":"#d9d4c4","rarity":3,"full":true,"old":&"black_balaclava"},
	&"gold_mask":{"name":"Goldmaske","slot":&"mask","color":"#cfa136","rarity":5,"full":true,"old":&"black_balaclava"},
	&"watch_swotch":{"name":"Swotch „Bubblegum“","slot":&"watch","color":"#ff5fa2","dial":"#fff4c8","form":&"round","strap":&"rubber","rarity":1,"value":45},
	&"watch_cassio":{"name":"Cassio F-19W","slot":&"watch","color":"#23262b","dial":"#9fb39a","form":&"square","strap":&"rubber","rarity":1,"value":30},
	&"watch_diver":{"name":"Taucheruhr „Baggersee“","slot":&"watch","color":"#2b2f35","dial":"#1f5fa8","form":&"round","strap":&"rubber","rarity":2,"value":140},
	&"watch_classic":{"name":"Dresswatch „Konfirmation“","slot":&"watch","color":"#c9a45a","dial":"#f3ede0","form":&"round","strap":&"leather","rarity":2,"value":180},
	&"watch_omegon":{"name":"Omegon Speedmeister","slot":&"watch","color":"#c3c8cc","dial":"#17181b","form":&"round","strap":&"leather","rarity":3,"value":1900},
	&"watch_hublo":{"name":"Hublo Big Bäng","slot":&"watch","color":"#2a2b2e","dial":"#c23a2a","form":&"round","strap":&"rubber","rarity":3,"value":2600},
	&"watch_rolax":{"name":"Rolax Submarinor","slot":&"watch","color":"#cfd4d8","dial":"#0f3d2a","form":&"round","strap":&"metal","rarity":4,"value":6500},
	&"watch_rolax_gold":{"name":"Rolax Daytoner Gold","slot":&"watch","color":"#dcae42","dial":"#f3e6bd","form":&"round","strap":&"metal","rarity":4,"value":9800},
	&"watch_odemar":{"name":"Odemar Piqué Royal Eiche","slot":&"watch","color":"#c9ced2","dial":"#1d3a66","form":&"octagon","strap":&"metal","rarity":4,"value":12000},
	&"watch_patrick":{"name":"Patrick Philippe Nautiloss","slot":&"watch","color":"#e0b04a","dial":"#20242c","form":&"octagon","strap":&"leather","rarity":5,"value":24000},
	&"watch_iced":{"name":"Rolax „Eiszeit“ mit Diamanten","slot":&"watch","color":"#e8f3fa","dial":"#dff4ff","form":&"round","strap":&"metal","rarity":5,"value":38000},
	&"vespers_hat":{"name":"Vespers alter Zylinder","slot":&"headwear"},
	&"crew_tee":{"name":"T-Shirt","slot":&"shirt","color":"#3f5470"},
	&"burgundy_tee":{"name":"Bordeauxrotes T-Shirt","slot":&"shirt","color":"#842f48","old":&"crew_tee"},
	&"county_blazer":{"name":"Dunkles Sakko","slot":&"shirt","color":"#242731","cut":&"suit"},
	&"work_gloves":{"name":"Handschuhe","slot":&"gloves","color":"#a98149"},
	&"knit_gloves":{"name":"Strickhandschuhe","slot":&"gloves","color":"#4a5d78","old":&"work_gloves"},
	&"leather_gloves":{"name":"Lederhandschuhe","slot":&"gloves","color":"#242225"},
	&"tactical_gloves":{"name":"Taktische Handschuhe","slot":&"gloves","color":"#4d5342","old":&"work_gloves"},
	&"white_mask":{"name":"Weiße Maske","slot":&"mask","color":"#e6e3da","full":true},
	&"hawaiian_shirt": {"name": "Hawaii-Hemd", "slot": &"shirt"},
	&"sunglasses": {"name": "Sonnenbrille", "slot": &"eyewear"},
	&"light_vest": {"name": "Leichte Schutzweste", "slot": &"vest", "color": "#647460", "speed": 0.98,
		"protection": [0.45, 0.20, 0.05, 0.0, 0.0], "armor": 25, "run": 0.96},
	&"patrol_vest": {"name": "Streifenweste", "slot": &"vest", "color": "#344253", "speed": 0.94,
		"protection": [0.58, 0.50, 0.32, 0.18, 0.05], "armor": 50, "run": 0.86},
	&"heavy_vest": {"name": "Schwere Schutzweste", "slot": &"vest", "color": "#41484a", "speed": 0.88,
		"protection": [0.70, 0.66, 0.60, 0.55, 0.28], "armor": 100, "run": 0.70},
	# Tauchen (county_diving.gd): Brille für klare Sicht, Flaschen mit so vielen Sekunden Luft auf dem Rücken statt einer Weste.
	&"dive_mask": {"name": "Taucherbrille", "slot": &"eyewear", "color": "#2b6f8f", "rarity": 2, "form": &"dive", "dive": true},
	&"air_tank": {"name": "Luftflasche", "slot": &"vest", "color": "#d9a62e", "rarity": 2, "speed": 0.94,
		"protection": [0.0, 0.0, 0.0, 0.0, 0.0], "armor": 0, "run": 0.88, "air": 180},
	&"air_tank_twin": {"name": "Doppel-Luftflasche", "slot": &"vest", "color": "#3f7f86", "rarity": 3, "speed": 0.88,
		"protection": [0.0, 0.0, 0.0, 0.0, 0.0], "armor": 0, "run": 0.76, "air": 480},
	# Geschenke der besonderen Figuren, je eines für die erste volle Zuneigung (friend_rewards.gd). Nirgends zu kaufen.
	&"event_jacket":{"name":"Jacke „Held der Gasse“","slot":&"shirt","color":"#2f7fb8","cut":&"long","rarity":4,"friend":true},
	&"event_cap":{"name":"Kappe „Zur richtigen Zeit“","slot":&"headwear","color":"#3fa7d6","rarity":4,"form":&"cap","friend":true},
	&"event_sneakers":{"name":"Sneaker „Gassensprinter“","slot":&"shoes","color":"#7fd4ff","rarity":4,"sole":"#f4f1e8","friend":true},
	&"friend_crow_hat":{"name":"Nachtweyhs Krähenhut","slot":&"headwear","color":"#141318","rarity":4,"friend":true,"form":&"fedora"},
	&"friend_moth_cardigan":{"name":"Mutter Mottes Strickjacke","slot":&"shirt","color":"#8d7f9c","rarity":4,"friend":true,"cut":&"long"},
	&"friend_lab_coat":{"name":"Doktor Qualms Laborkittel","slot":&"shirt","color":"#d9ead2","rarity":4,"friend":true,"cut":&"long"},
	&"friend_seven_watch":{"name":"Silas' siebte Uhr","slot":&"watch","color":"#a8642f","rarity":4,"friend":true,"dial":"#e9d7a0","form":&"octagon","strap":&"leather","value":0},
	&"friend_customs_cap":{"name":"Zollmütze „Kontrolle“","slot":&"headwear","color":"#2f4a5c","rarity":4,"friend":true,"form":&"cap"},
	&"friend_family_suit":{"name":"Vitos Familienanzug","slot":&"shirt","color":"#2b2320","rarity":4,"friend":true,"cut":&"suit"},
	&"friend_thunder_gloves":{"name":"Donnerhalls Schmiedehandschuhe","slot":&"gloves","color":"#7a3b1c","rarity":4,"friend":true},
	&"friend_shooter_glasses":{"name":"Ruths Schießbrille","slot":&"eyewear","color":"#e0a53a","rarity":4,"friend":true,"form":&"aviator"},
	&"friend_silk_suit":{"name":"Seidenanzug „Mitternacht“","slot":&"shirt","color":"#3a1f55","rarity":4,"friend":true,"cut":&"suit"},
	&"friend_orange_shirt":{"name":"Fabrizios Traum in Orange","slot":&"shirt","color":"#ff7a1f","rarity":4,"friend":true,"cut":&"shirt"},
	&"friend_market_boots":{"name":"Kohlhammers Marktstiefel","slot":&"shoes","color":"#4d7a3a","rarity":4,"friend":true,"sole":"#26301f","form":&"boot"},
	&"friend_bunker_vest":{"name":"Bunkerjacke „Haltbar bis 2099“","slot":&"shirt","color":"#6a6a4a","rarity":4,"friend":true,"cut":&"long","extra":&"hood"},
	&"friend_oracle_glasses":{"name":"Kassandras Orakelbrille","slot":&"eyewear","color":"#8a5ac0","rarity":4,"friend":true,"form":&"round"},
	&"friend_barista_shirt":{"name":"Enzos Schwarzbrand-Hemd","slot":&"shirt","color":"#2a1a12","rarity":4,"friend":true,"cut":&"shirt"},
	&"friend_steam_boots":{"name":"Volldampf-Stiefel","slot":&"shoes","color":"#ff3f8e","rarity":4,"friend":true,"sole":"#2a2a2c","form":&"boot"},
	&"friend_cinnamon_beanie":{"name":"Schwester Zimts Strickmütze","slot":&"headwear","color":"#a5622e","rarity":4,"friend":true,"form":&"beanie"},
	&"friend_karat_watch":{"name":"Cassius' Vierundzwanziger","slot":&"watch","color":"#f0c040","rarity":4,"friend":true,"dial":"#101010","form":&"octagon","strap":&"metal","value":0},
	&"friend_countess_crown":{"name":"Opalias Reisekrone","slot":&"headwear","color":"#2f8a6a","rarity":4,"friend":true,"form":&"crown"},
	&"friend_fuel_cap":{"name":"Ottos Tankwartkappe","slot":&"headwear","color":"#d8872a","rarity":4,"friend":true,"form":&"cap"},
	&"friend_biker_jacket":{"name":"Kutte „Rußpartikel“","slot":&"shirt","color":"#23201f","rarity":4,"friend":true,"cut":&"long","extra":&"leather"},
	&"friend_master_overall":{"name":"Schorschs Meisterhose","slot":&"pants","color":"#2f4d78","rarity":4,"friend":true,"cloth":&"denim"},
	&"friend_spark_gloves":{"name":"Fritzis Funkenhandschuhe","slot":&"gloves","color":"#ff7a1f","rarity":4,"friend":true},
	&"friend_iron_boots":{"name":"Iwans Eisenstiefel","slot":&"shoes","color":"#5a5f66","rarity":4,"friend":true,"sole":"#1c1d20","form":&"boot"},
	&"friend_chrome_glasses":{"name":"Rockys Chrombrille","slot":&"eyewear","color":"#dfe6ea","rarity":4,"friend":true,"form":&"aviator"},
	&"friend_discount_shoes":{"name":"Schuhe „Minus 20 Prozent“","slot":&"shoes","color":"#4a7ab0","rarity":4,"friend":true,"sole":"#f2e34a"},
	&"friend_fox_mask":{"name":"Neonfuchs' Maske","slot":&"mask","color":"#ff7a2a","rarity":4,"friend":true,"full":true},
	&"friend_bolle_shirt":{"name":"Bolles Glücksshirt mit Ölfleck","slot":&"shirt","color":"#7f8c6a","rarity":4,"friend":true,"cut":&"tee"},
	&"friend_nitro_jacket":{"name":"Nitro-Neles Rennjacke","slot":&"shirt","color":"#ff2f8f","rarity":4,"friend":true,"cut":&"long","extra":&"track"},
	&"friend_piston_jacket":{"name":"Kalles Kolbenjacke","slot":&"shirt","color":"#c99a4a","rarity":4,"friend":true,"cut":&"long","extra":&"denim"},
	&"friend_queen_pants":{"name":"Veras Königinnenhose","slot":&"pants","color":"#b01f3a","rarity":4,"friend":true,"cloth":&"leather"},
	&"friend_leopard_shirt":{"name":"Tonis Leopardenhemd (fast echt)","slot":&"shirt","color":"#d09a45","rarity":4,"friend":true,"cut":&"shirt","extra":&"flannel"},
	&"friend_rubber_boots":{"name":"Egons Gummistiefel (isoliert)","slot":&"shoes","color":"#e8c92a","rarity":4,"friend":true,"sole":"#1a1a1a","form":&"boot"},
	&"friend_vesper_gloves":{"name":"Vespers weiße Handschuhe","slot":&"gloves","color":"#f1eee6","rarity":4,"friend":true},
	&"friend_valerie_bandana":{"name":"Valeries Seidentuch","slot":&"mask","color":"#b3192f","rarity":4,"friend":true},
	&"friend_courier_sneakers":{"name":"Milas Kurierschuhe","slot":&"shoes","color":"#36d0c0","rarity":4,"friend":true,"sole":"#ffffff"},
	&"friend_guard_vest":{"name":"Ronjas Leibwächterweste","slot":&"vest","color":"#7a1626","rarity":4,"friend":true,"speed":0.97,"protection":[0.62,0.55,0.38,0.22,0.08],"armor":60,"run":0.92},
	&"friend_key_watch":{"name":"Rosalies Schlüsseluhr","slot":&"watch","color":"#e59ac0","rarity":4,"friend":true,"dial":"#fff0f6","form":&"round","strap":&"leather","value":0},
	&"friend_safe_glasses":{"name":"Margots Tresorbrille","slot":&"eyewear","color":"#8f1426","rarity":4,"friend":true,"form":&"round"},
	# Kopfschmuck der seltenen Bosse (bosses.gd), fällt nur bei ihnen.
	&"trophy_zahnarzt":{"name":"Stahlgebiss mit Stirnspiegel","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"zahnarzt"},
	&"trophy_napalm":{"name":"Tante Napalms Lockenwickler","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"napalm"},
	&"trophy_beton":{"name":"Kegelkrone der Lady Beton","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"beton"},
	&"trophy_schrott":{"name":"Krone des Schrottkönigs","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"schrott"},
	&"trophy_disko":{"name":"Afro mit Spiegelkugel","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"disko"},
	&"trophy_metzger":{"name":"Schweinsmaske von Block 9","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"metzger"},
	&"trophy_imkerin":{"name":"Schleierhut der Imkerin","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"imkerin"},
	&"trophy_puppe":{"name":"Gesicht des Puppenspielers","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"puppe"},
	&"trophy_taucher":{"name":"Tiefseehelm","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"taucher"},
	&"trophy_shogun":{"name":"Helm von Reihe 3","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"shogun"},
	&"trophy_tornado":{"name":"Maske von El Tornado","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"tornado"},
	&"trophy_ratten":{"name":"Kerzenkrone der Kaiserin","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"ratten"},
	&"trophy_bulldogge":{"name":"Bulldoggen-Helm","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"bulldogge"},
	&"trophy_splitter":{"name":"Oberst Splitters Mütze","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"splitter"},
	&"trophy_frost":{"name":"Frosts Hut","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"frost"},
	&"trophy_blattgold":{"name":"Münzzylinder","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"blattgold"},
	&"trophy_contessa":{"name":"Diadem der Contessa","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"contessa"},
	# Startkleidung vom Straßenrand (player_gear.gd dress_rags). Schuhe gibt es keine.
	&"rag_beanie":{"name":"Alte Beanie","slot":&"headwear","color":"#5b5142","rarity":1,"rags":true,"form":&"old_beanie"},
	&"rag_sweater":{"name":"Zerrissener Pullover","slot":&"shirt","color":"#6d6248","cut":&"long","rarity":1,"rags":true,"extra":&"torn"},
	&"rag_jeans":{"name":"Zerrissene Jeans","slot":&"pants","color":"#4d5f78","rarity":1,"rags":true,"cloth":&"denim","extra":&"torn"},
	&"trophy_treibjagd":{"name":"Geweih des Grafen","slot":&"headwear","color":"#ffffff","rarity":5,"friend":true,"form":&"trophy","boss":&"treibjagd"},
	# Überfallmasken, eigene Entwürfe (wearable_models.gd _heist). Neue Masken immer hinten anhängen.
	&"heist_pig":{"name":"Sparschwein","slot":&"mask","color":"#f0a0ae","rarity":2,"full":true,"form":&"pig"},
	&"heist_owl":{"name":"Nachtschicht-Uhu","slot":&"mask","color":"#7a5a3c","rarity":3,"full":true,"form":&"owl"},
	&"heist_vault":{"name":"Tresorgesicht","slot":&"mask","color":"#7d8890","rarity":4,"full":true,"form":&"vault"},
	&"heist_card":{"name":"Karo-König","slot":&"mask","color":"#efe8d6","rarity":3,"full":true,"form":&"card"},
	&"heist_robot":{"name":"Blechkumpel","slot":&"mask","color":"#5fa7a0","rarity":3,"full":true,"form":&"robot"},
	&"heist_shark":{"name":"Kredithai","slot":&"mask","color":"#5d7c93","rarity":4,"full":true,"form":&"shark"},
	&"heist_harlequin":{"name":"Halbe-Halbe","slot":&"mask","color":"#f1eee6","rarity":3,"full":true,"form":&"harlequin"},
	&"heist_pumpkin":{"name":"Erntedank","slot":&"mask","color":"#e2761b","rarity":2,"full":true,"form":&"pumpkin"},
	&"heist_deer":{"name":"Hirsch im Scheinwerfer","slot":&"mask","color":"#9a6a42","rarity":4,"full":true,"form":&"deer"},
	&"heist_plague":{"name":"Doktor Schnabel","slot":&"mask","color":"#2a2622","rarity":5,"full":true,"form":&"plague"},
	&"d_shirt":{"name":"D-Klasse-Hemd","slot":&"shirt","color":"#d9721c","cut":&"long","rarity":2},
	&"d_pants":{"name":"D-Klasse-Hose","slot":&"pants","color":"#c96616","rarity":2,"cloth":&"cotton"},
}

const AMMO_GROUPS := [
	"Kurzwaffen", "Schrot", "Karabiner", "Gewehre", "Schwere Munition",
]


## Früher gab es viele Stücke doppelt in anderen Farben. Heute färbt und mustert man das eine, das geblieben ist;
## die alten Einträge ("old") gibt es nur noch für Passanten und alte Spielstände (player_gear.gd tauscht sie um).
static func kept(id: StringName) -> StringName:
	return item(id).get("old",id)


static func item(id: StringName) -> Dictionary:
	return ITEMS.get(id, {})


## tee = kurze Ärmel; long, shirt und suit bedecken alles bis zu den Händen.
static func cut(outfit: Dictionary, style: int) -> StringName:
	var shirt: StringName = outfit.get(&"shirt",&"")
	return item(shirt).get("cut",&"tee") if shirt!=&"" else CUTS[clampi(style,0,CUTS.size()-1)]


static func protection(vest: StringName, caliber: StringName) -> float:
	var group := _ammo_group(caliber)
	var profile := item(vest)
	if group < 0 or profile.is_empty() or not profile.has("protection"):
		return 0.0
	return profile.protection[group]


## Zusätzliche Lebenspunkte einer frischen Weste.
static func armor(vest: StringName) -> int:
	return item(vest).get("armor",0)


## Schwere Westen bremsen vor allem beim Rennen.
static func run_multiplier(vest: StringName) -> float:
	return item(vest).get("run",1.0)


static func movement_multiplier(vest: StringName) -> float:
	return item(vest).get("speed", 1.0)


## Farbe eines Stücks, umgefärbt oder ab Werk.
static func color(id: StringName, dyes := {}, plain: Variant = Color.WHITE) -> Color:
	return Color(dyes.get(id,item(id).get("color",plain)))


## Alle Stücke eines Platzes in fester Reihenfolge, vorne „nichts“. Daraus wird die Nummer für die Mitspieler.
static var _lists := {}
static func list(slot: StringName) -> Array:
	if not _lists.has(slot):
		var ids: Array = [&""]
		for id in ITEMS:
			if ITEMS[id].slot==slot:
				ids.append(id)
		_lists[slot] = ids
	return _lists[slot]


## Sechs Bit je Platz: neun Plätze passen in eine Zahl.
static func encode(outfit: Dictionary) -> int:
	var value := 0
	var shift := 0
	for slot in SLOTS:
		value |= maxi(0,list(slot).find(outfit.get(slot,&"")))<<shift
		shift += 6
	return value


static func decode(value: int) -> Dictionary:
	var outfit := {}
	var shift := 0
	for slot in SLOTS:
		var ids := list(slot)
		outfit[slot] = ids[mini((value>>shift)&63,ids.size()-1)]
		shift += 6
	return outfit


## Uhren zum Finden: seltene fallen seltener. &"" = keine. luck: wie wahrscheinlich überhaupt eine da ist.
const WATCH_ODDS := {1:46,2:30,3:15,4:7,5:2}
static func find_watch(rng: RandomNumberGenerator, luck: float, bonus := 0) -> StringName:
	if rng.randf()>luck:
		return &""
	var pick := rng.randi_range(1,100)
	for level: int in WATCH_ODDS:
		pick -= WATCH_ODDS[level]
		if pick<=0:
			var rank := mini(5,level+bonus)
			var fits := list(&"watch").filter(func(id): return id!=&"" and ITEMS[id].rarity==rank and not ITEMS[id].has("friend"))
			return fits[rng.randi_range(0,fits.size()-1)]
	return &""


static func _ammo_group(caliber: StringName) -> int:
	match caliber:
		&"rounds", &"ammo_45acp", &"ammo_357", &"ammo_45colt", &"ammo_57", &"ammo_flare": return 0
		&"ammo_12g": return 1
		&"ammo_556", &"ammo_76239", &"ammo_arrow": return 2
		&"ammo_76251", &"ammo_3030", &"ammo_308": return 3
		&"ammo_50": return 4
	return -1
