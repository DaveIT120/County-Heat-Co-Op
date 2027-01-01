extends RefCounted
## Gegner für die Enzyklopädie: wer es ist, wo man ihn trifft, was er bei sich haben kann und wie oft man ihn besiegt hat.
## Zivilisten stehen in CIVILIANS: Sie gelten als bekannt, sobald man sie einmal gesehen hat (county_bestiary.gd).
## Händler und Kontakte gehören nicht hinein.
##
## Neuer Gegner: Eintrag in PEOPLE, Erkennung in kind_of(). Die Beute muss zu city_resident.gd (take_death_items) passen.

const Catalog := preload("res://weapon_catalog.gd")
const Book := preload("res://encyclopedia.gd")
const Bosses := preload("res://bosses.gd")
const Looks := preload("res://gang_looks.gd")
const Outfits := preload("res://outfit_catalog.gd")
const PREFIX := "gegner_"
const GROUPS := ["Polizei und Armee","Wachleute","Banden","Bosse","Einzelgänger","Kanäle","Zivilisten","SCPs","Personal der Anlage","Mobile Task Force","Fremde Gruppe","O5-Rat"]

## group, name, life, where, text, look, guns (sicher eine davon), loot: [Gegenstand, Prozent]
const PEOPLE := {
	&"officer":{"group":0,"name":"Streifenpolizist","life":100,"rarity":1,"where":"Überall in der Stadt, ab einem Stern gezielt","text":"Kommt zu zweit im Wagen, geht in Deckung und ruft Verstärkung.",
		"look":{"police":true},"guns":[&"pistol",&"police_smg",&"pump_shotgun"],"loot":[[&"baton",60]]},
	&"crooked":{"group":0,"name":"Korrupter Polizist","life":140,"rarity":3,"where":"Selten und allein auf Streife","text":"Kassiert auf eigene Rechnung. Wer nicht zahlt, bekommt Ärger.",
		"look":{"police":true,"seed":5},"guns":[&"heavy_pistol"],"loot":[[&"cash_bundle",100],[&"baton",60]]},
	&"swat":{"group":0,"name":"SWAT","life":100,"rarity":2,"where":"Ab drei Sternen und bei großen Überfällen","text":"Schwere Weste, Helm und lange Waffen. Stürmt Räume zusammen mit anderen.",
		"look":{"police":true,"uniform":"swat"},"guns":[&"light_carbine",&"police_smg",&"pump_shotgun",&"pdw"],"loot":[[&"heavy_vest",100],[&"tactical_gloves",33]]},
	&"swat_shield":{"group":0,"name":"SWAT mit Schild","life":100,"rarity":3,"where":"Vorn im SWAT-Trupp","text":"Der Schild hält Kugeln von vorn ab. Von der Seite oder in die Beine geht es.",
		"look":{"police":true,"uniform":"swat_shield"},"guns":[&"pistol"],"loot":[[&"heavy_vest",100],[&"tactical_gloves",33]]},
	&"swat_medic":{"group":0,"name":"SWAT-Sanitäter","life":100,"rarity":3,"where":"Hinten im SWAT-Trupp","text":"Holt Verletzte zurück in den Kampf. Lohnt sich als erstes Ziel.",
		"look":{"police":true,"uniform":"swat_medic"},"guns":[&"pistol"],"loot":[[&"heavy_vest",100],[&"tactical_gloves",33]]},
	&"fbi":{"group":0,"name":"FBI-Agent","life":100,"rarity":3,"where":"Blockaden bei hohen Sternen","text":"Sperrt Straßen mit schwarzen Wagen und wartet dahinter.",
		"look":{"police":true,"uniform":"fbi"},"guns":[&"pistol",&"police_smg",&"pump_shotgun"],"loot":[[&"light_vest",100],[&"tactical_gloves",33]]},
	&"ghost":{"group":0,"name":"FBI-Schatten","life":150,"rarity":4,"where":"Selten, sobald man gesucht wird. Kommt durch die Lüftung","text":"Steht auf keiner Karte. Springt einen an, boxt und schießt mit Schalldämpfer. Den Arm verliert er erst beim zweiten Treffer.",
		"look":{"police":true,"uniform":"ghost"},"guns":[&"pistol"],"loot":[[&"light_vest",100],[&"tactical_gloves",33]]},
	&"military":{"group":0,"name":"Soldat","life":100,"rarity":3,"where":"Luftwaffenstützpunkt und bei sechs Sternen","text":"Bewacht den Stützpunkt mit Karabiner. Unbefugte werden ohne Warnung beschossen.",
		"look":{"police":true,"uniform":"military"},"guns":[&"light_carbine"],"loot":[[&"light_vest",100],[&"tactical_gloves",33]]},
	&"security":{"group":1,"name":"Sicherheitsdienst","life":100,"rarity":1,"where":"Banken, Casino und feine Häuser","text":"Dreht feste Runden. Wer den Weg kennt, kommt ungesehen vorbei.",
		"look":{"uniform":"security"},"guns":[&"pistol"],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"stash_guard":{"group":1,"name":"Wachposten","life":100,"rarity":2,"where":"Verstecke der Unterwelt","text":"Bewacht Ware, die niemand meldet. Ruft darum auch nie die Polizei.",
		"look":{"seed":3},"guns":[&"pistol"],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"armored_guard":{"group":1,"name":"Gepanzerter Wachposten","life":100,"rarity":3,"where":"Große Verstecke","text":"Weste, Helm und Karabiner. Steht immer beim besten Schrank.",
		"look":{"uniform":"swat"},"guns":[&"light_carbine"],"loot":[[&"heavy_vest",100],[&"tactical_gloves",33],[&"watch",12]]},
	&"bodyguard":{"group":1,"name":"Leibwächter","life":150,"rarity":2,"where":"Neben reichen Leuten auf der Straße","text":"Schießt, sobald jemand seinem Chef mit Waffe zu nahe kommt.",
		"look":{"outfit":{&"shirt":&"navy_suit",&"eyewear":&"sunglasses",&"shoes":&"dress_shoes"},"seed":9},"guns":[&"heavy_pistol"],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"office_guard":{"group":1,"name":"Amtswache","life":100,"rarity":2,"where":"Im und um das Uhrwerk","text":"Trägt Taschenlampe und Schlüsselbund. Zählt jede Stunde mit.",
		"look":{"police":true,"uniform":"office_guard","color":"#2c3342"},"guns":[&"pistol",&"heavy_pistol",&"machine_pistol"],"loot":[[&"primary_ammo",100]]},
	&"office_supervisor":{"group":1,"name":"Oberwachtmeister","life":100,"rarity":3,"where":"Im und um das Uhrwerk","text":"Führt die Amtswache an und löst den Alarm aus.",
		"look":{"police":true,"uniform":"office_supervisor","color":"#2c3342"},"guns":[&"pistol",&"heavy_pistol",&"machine_pistol"],"loot":[[&"primary_ammo",100]]},
	&"member":{"group":2,"name":"Bandenmitglied","life":100,"rarity":1,"where":"In den Bandengebieten auf der Karte","text":"Lässt einen in Ruhe, bis man anfängt. Dann ruft er die anderen.",
		"look":{"sets":["h_tuch","b_daune"],"tint":"#8f2f2a"},"guns":[&"pistol",&"heavy_pistol",&"machine_pistol",&"pump_shotgun"],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"mafia":{"group":2,"name":"Mafioso","life":100,"rarity":3,"where":"Schwarze Wagen nach einem Raub bei den Falschen","text":"Fährt außen am Wagen mit und feuert mit dem Karabiner.",
		"look":{"police":true,"uniform":"mafia"},"guns":[&"light_carbine"],"loot":[[&"cash_bundle",100],[&"leather_gloves",33],[&"watch",30]]},
	&"boss":{"group":3,"name":"Bandenboss","life":390,"rarity":3,"where":"Kommt, wenn seine Leute im Viertel gefallen sind","text":"Jeder sieht anders aus und hat eine eigene Gemeinheit: Granaten, Rauch, Molotows oder Verstärkung.",
		"look":{"sets":["h_stahl","b_kutte","x_kette"],"tint":"#5a1f1f"},"guns":[&"heavy_pistol",&"glock_auto",&"pump_shotgun",&"machine_pistol",&"full_rifle",&"lever_rifle",&"sawed_shotgun",&"vector_smg",&"drum_shotgun"],"loot":[[&"cash_bundle",100],[&"gold_ingot",25],[&"gold_watch",20],[&"watch",12]]},
	&"kranich":{"group":3,"name":"Direktor Aurel Kranich","life":900,"rarity":5,"where":"Dach des Uhrwerks","text":"Hüter der gezählten Stunden. Zählt mit, wie lange man noch hat.",
		"look":{"police":true,"uniform":"kranich"},"guns":[],"loot":[[&"gold_revolvers",100]]},
	&"psycho":{"group":4,"name":"Maskierter Mörder","life":130,"rarity":4,"where":"Sehr selten zwischen den Passanten","text":"Schleicht jemandem hinterher, bis keiner hinsieht. Wer ihn stoppt, wird belohnt.",
		"look":{"sets":["h_haube","b_mantel","x_axt"],"tint":"#5a1f1f"},"guns":[],"loot":[[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"blitzer":{"group":0,"name":"Blitzer","life":140,"rarity":3,"where":"Ab drei Sternen zwischen den Streifen","text":"Trägt einen Akku auf dem Rücken. Lädt hörbar auf und schickt dann einen Blitz. Geh vorher in Deckung.",
		"look":{"sets":["h_visier","b_swat"],"tint":"#2f7f9a","kit":true},"guns":[],"loot":[[&"prod",35],[&"tactical_gloves",40],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"rammbock":{"group":0,"name":"Rammbock","life":320,"rarity":4,"where":"Ab drei Sternen, selten allein","text":"Stürmt geradeaus und wirft jeden um. Weich aus: Läuft er gegen eine Wand, ist er benommen und ungeschützt.",
		"look":{"sets":["h_swat","b_swat"],"tint":"#6a5a2a","kit":true},"guns":[],"loot":[[&"heavy_vest",60],[&"sledge",30],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"nadel":{"group":0,"name":"Nadel","life":100,"rarity":4,"where":"Ab drei Sternen, weit weg vom Geschehen","text":"Zielt knapp zwei Sekunden mit rotem Laser. Der Laser hängt hinterher, Bewegung und Deckung retten dich.",
		"look":{"sets":["h_haube","b_streife"],"tint":"#4a5a3a","kit":true},"guns":[&"bolt_rifle"],"loot":[[&"scope",30],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"nebelkraehe":{"group":0,"name":"Nebelkrähe","life":130,"rarity":3,"where":"Ab drei Sternen","text":"Wirft Rauch und kommt mit der Flinte hindurch. Ihr Gasfilter macht ihr nichts aus dem Nebel.",
		"look":{"sets":["h_gas","b_swat"],"tint":"#59636b","kit":true},"guns":[&"pump_shotgun"],"loot":[[&"smoke_grenade",80],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"zuendler":{"group":2,"name":"Zündler","life":150,"rarity":4,"where":"In Bandenvierteln, sobald gekämpft wird","text":"Flammenwerfer auf kurze Strecke, selbst feuerfest. Nach seinem Tod geht der Tank hoch, also Abstand.",
		"look":{"sets":["h_brand","b_leder"],"tint":"#c2561c","kit":true},"guns":[],"loot":[[&"gas_cartridge",90],[&"molotov",50],[&"flamethrower",6],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"knallfrosch":{"group":2,"name":"Knallfrosch","life":110,"rarity":3,"where":"In Bandenvierteln, sobald gekämpft wird","text":"Wirft Granaten aus der Entfernung. Aus der Nähe fällt ihm nichts mehr ein.",
		"look":{"sets":["h_irokese","b_weste","x_patronen"],"tint":"#a3212b","kit":true},"guns":[],"loot":[[&"grenade",85],[&"flashbang",35],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"einpeitscher":{"group":2,"name":"Einpeitscher","life":130,"rarity":3,"where":"In Bandenvierteln, sobald gekämpft wird","text":"Brüllt durchs Megafon, heilt damit alle ringsum und treibt sie an. Zuerst ausschalten.",
		"look":{"sets":["h_grinsen","b_samt"],"tint":"#6d3a8a","kit":true},"guns":[],"loot":[[&"first_aid",60],[&"gold_ingot",20],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"fallensteller":{"group":4,"name":"Fallensteller","life":140,"rarity":4,"where":"Selten, wenn man mit Maske unterwegs ist","text":"Schießt ein Netz dorthin, wo du gerade stehst. Hängst du drin, reiß dich mit der Benutzen-Taste los.",
		"look":{"sets":["h_klappe","b_pelz","x_schal"],"tint":"#5b6b3a","kit":true},"guns":[],"loot":[[&"baton",50],[&"crossbow",12],[&"ammo_arrow",60],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"kettenhund":{"group":4,"name":"Kettenhund","life":230,"rarity":4,"where":"Selten, wenn man mit Maske unterwegs ist, eher nachts","text":"Man hört ihn, bevor man ihn sieht. Harte Treffer bringen ihn aus dem Tritt.",
		"look":{"sets":["h_eisen","b_kutte","x_kette"],"tint":"#7a2a1c","kit":true},"guns":[],"loot":[[&"chainsaw",100],[&"cleaver",25],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"schattenklinge":{"group":4,"name":"Schattenklinge","life":120,"rarity":5,"where":"Selten, wenn man mit Maske unterwegs ist, eher nachts","text":"Löst sich in Rauch auf und steht hinter dir. Sofort umdrehen oder losrennen.",
		"look":{"sets":["h_witwe","b_mantel"],"tint":"#2a2438","kit":true},"guns":[],"loot":[[&"katana",20],[&"smoke_grenade",50],[&"cash_bundle",100],[&"gold_watch",20],[&"watch",12]]},
	&"agent_null":{"group":4,"name":"Agent Null","life":0,"rarity":5,"where":"Hinter einer Metalltür mit Zahlencode","text":"Offiziell gibt es ihn nicht. Den Raum auch nicht.",
		"look":{"color":"#23272c","face":{"skin":1,"hair":0,"cut":0,"face":0,"eyes":1},"outfit":{&"shirt":&"navy_suit",&"pants":&"suit_pants",&"shoes":&"dress_shoes",&"eyewear":&"sunglasses"},"dyes":{&"navy_suit":"#23272c",&"suit_pants":"#23272c"}},"guns":[],"loot":[[&"spy_watch",100]]},
}

## Zivilisten. Neuer Eintrag: hier und in civil_kind().
const CIVILIANS := {
	&"bewohner":{"group":6,"name":"Bewohner","life":0,"rarity":1,"where":"Überall, zu Hause und auf dem Gehweg","text":"Grüßt, meckert oder redet über Laminat. Ruft die Polizei, wenn er etwas sieht.","look":{"outfit":{&"shirt":&"flannel_shirt"},"seed":4}},
	&"kassierer":{"group":6,"name":"Kassierer","life":0,"rarity":1,"where":"Hinter der Kasse in Läden und Banken","text":"Hände hoch bei vorgehaltener Waffe. Manche drücken vorher den Knopf unter der Theke.","look":{"outfit":{&"shirt":&"white_shirt"},"seed":12}},
	&"neighbor":{"group":6,"name":"Nachbar","life":0,"rarity":1,"where":"Auf den Gehwegen","text":"Bäcker, Lehrerin, Postbote. Freundlich, solange man es auch ist.","look":{"outfit":{&"shirt":&"olive_tee"},"seed":7}},
	&"jogger":{"group":6,"name":"Jogger","life":0,"rarity":1,"where":"Auf den Gehwegen","text":"Trainiert für den Halbmarathon. Läuft auch vor Ärger ziemlich schnell weg.","look":{"outfit":{&"shirt":&"red_track_jacket",&"pants":&"track_pants",&"shoes":&"white_sneakers"},"seed":15}},
	&"tourist":{"group":6,"name":"Tourist","life":0,"rarity":1,"where":"Auf den Gehwegen","text":"Auf Städtereise und beeindruckt von allem.","look":{"outfit":{&"shirt":&"white_tee",&"headwear":&"bucket_hat",&"eyewear":&"sunglasses"},"seed":21}},
	&"granny":{"group":6,"name":"Rentnerin","life":0,"rarity":1,"where":"Auf den Gehwegen","text":"Hat Zeit, eine Handtasche und zu allem eine Meinung.","look":{"outfit":{&"shirt":&"brown_leather_jacket",&"eyewear":&"round_glasses"},"face":{"hair":4,"style":3,"skin":1,"build":1}}},
	&"rich":{"group":6,"name":"Reicher","life":0,"rarity":2,"where":"Auf den Gehwegen, nie allein","text":"Goldene Uhr, dicke Brieftasche, ein bis zwei Leibwächter.","look":{"outfit":{&"shirt":&"gold_suit",&"shoes":&"dress_shoes",&"eyewear":&"sunglasses"},"seed":33}},
	&"influencer":{"group":6,"name":"Influencer","life":0,"rarity":2,"where":"Auf den Gehwegen","text":"Filmt alles, auch dich. Vor allem dich.","look":{"outfit":{&"shirt":&"pink_hoodie",&"eyewear":&"heart_glasses",&"shoes":&"white_sneakers"},"seed":38}},
	&"drunk":{"group":6,"name":"Stammgast","life":0,"rarity":2,"where":"Rund um die Kneipen","text":"Kommt aus der Kneipe und sucht den Weg. Den findet er meistens nicht.","look":{"outfit":{&"shirt":&"flannel_shirt",&"headwear":&"beanie"},"seed":41}},
	&"hero":{"group":6,"name":"Held des Alltags","life":0,"rarity":2,"where":"Auf den Gehwegen","text":"Greift ein, wenn jemand in Not ist. Manchmal mit Taser.","look":{"outfit":{&"shirt":&"red_track_jacket",&"pants":&"track_pants",&"headwear":&"red_cap"},"seed":44}},
	&"prophet":{"group":6,"name":"Prophet","life":0,"rarity":3,"where":"Selten, an Straßenecken","text":"Kennt die Wahrheit und gibt sie kostenlos weiter.","look":{"outfit":{&"shirt":&"white_shirt",&"headwear":&"cowboy_hat"},"seed":52}},
	&"thief":{"group":6,"name":"Taschendieb","life":0,"rarity":3,"where":"Sehr selten in der Menge","text":"Sieht aus wie jeder andere, bis deine Tasche leichter ist. Festnehmen bringt Geld.","look":{"outfit":{&"shirt":&"grey_hoodie",&"pants":&"cargo_pants",&"headwear":&"black_cap"},"seed":58}},
	&"geek":{"group":6,"name":"Nerd an der Sonne","life":0,"rarity":3,"where":"Sehr selten draußen","text":"Blinzelt viel. Will nur etwas essen und wieder nach Hause.","look":{"outfit":{&"shirt":&"black_hoodie",&"eyewear":&"round_glasses"},"seed":61}},
	&"nerd":{"group":6,"name":"Technik-Nerd","life":0,"rarity":3,"where":"In Häusern voller Kameras","text":"Sitzt am Laptop, lässt eine Drohne fliegen und sieht über seine Kameras mit.","look":{"outfit":{&"shirt":&"black_hoodie",&"eyewear":&"round_glasses"},"seed":64}},
	&"gasse":{"group":6,"name":"Leute aus der Gasse","life":0,"rarity":1,"where":"In den Gassen zwischen den Häusern","text":"Raucher, Obdachlose, Arbeiter in der Pause. Hören viel und sagen wenig der Polizei.","look":{"outfit":{&"shirt":&"olive_tee",&"headwear":&"rag_beanie"},"seed":71}},
	&"unterstadt":{"group":6,"name":"Bewohner der Unterstadt","life":0,"rarity":2,"where":"In der Unterstadt","text":"Lebt lieber unter der Straße als darüber.","look":{"outfit":{&"shirt":&"brown_leather_jacket",&"headwear":&"beanie"},"seed":76}},
	&"schlafwandler":{"group":6,"name":"Schlafwandler","life":0,"rarity":3,"where":"Nachts in manchen Wohnhäusern","text":"Läuft im Schlaf durchs Haus. Leise bleiben, sonst wacht er auf.","look":{"outfit":{&"shirt":&"white_tee",&"headwear":&"rag_beanie"},"seed":81}},
	&"opa_flinte":{"group":6,"name":"Opa Flinte","life":0,"rarity":3,"where":"Im Sessel mancher Wohnhäuser","text":"Schläft fest, bis es laut wird. Neben ihm lehnt eine Flinte.","look":{"outfit":{&"shirt":&"flannel_shirt",&"eyewear":&"round_glasses"},"face":{"hair":4,"style":2,"skin":1,"build":2}}},
	&"sammlerin":{"group":6,"name":"Sammlerin","life":0,"rarity":3,"where":"In manchen Wohnhäusern","text":"Hat ein ganz besonderes Stück versteckt. Eingeschüchtert verrät sie, wo.","look":{"outfit":{&"shirt":&"red_suit",&"eyewear":&"round_glasses"},"seed":86}},
	&"putzkraft":{"group":6,"name":"Putzkraft","life":0,"rarity":3,"where":"In manchen Wohnhäusern","text":"Wischt gründlich. Wer auf dem nassen Boden rennt, fliegt hin.","look":{"outfit":{&"shirt":&"olive_tee",&"gloves":&"work_gloves"},"seed":89}},
	&"zocker":{"group":6,"name":"Zocker","life":0,"rarity":3,"where":"Am Rechner mancher Wohnhäuser","text":"Hört unter dem Kopfhörer nichts, überträgt aber alles live.","look":{"outfit":{&"shirt":&"pink_hoodie"},"seed":93}},
	&"medic":{"group":6,"name":"Rettungsdienst","life":0,"rarity":2,"where":"Kommt, wenn jemand verletzt ist","text":"Versorgt Verletzte und bringt sie ins Krankenhaus.","look":{"uniform":"medic","color":"#e2582a","seed":5}},
	&"fire":{"group":6,"name":"Feuerwehr","life":0,"rarity":2,"where":"Kommt, wenn es brennt","text":"Löscht brennende Autos und Häuser. Hat für Diskussionen keine Zeit.","look":{"uniform":"fire","seed":8}},
}

## Die Anlage (facility/). Der Reiter bleibt ???, bis man zum ersten Mal dort war; Einträge kommen beim ersten Treffen.
## Kennung ohne „scp_“ ist die Nummer. show: Kreatur (Standard), "prop" Einrichtung aus build.gd, "relic" Fundstück.
const SITE := "scp_anlage"
const ANOMALIES := {
	&"scp_096":{"name":"096 · Der Lange","class":"EUCLID","rarity":3,"where":"Kauert in einer Ecke und weint","text":"Dürr, riesig, ein Gelenk zu viel in jedem Arm. Vor dem Gesicht liegen verwachsene Finger. Sieh es nicht zu lange an. Klappen sie auf, hast du noch zwei Sekunden."},
	&"scp_173":{"name":"173 · Die Statue","class":"EUCLID","rarity":3,"where":"Steht, wo eben noch nichts stand","text":"Eine verwitterte Grabfigur unter einem Schleier aus Stein. Bewegt sich nur, wenn niemand hinsieht. Alle paar Sekunden musst du blinzeln. Dagegen kommt See No Evil."},
	&"scp_682":{"name":"682 · Das Reptil","class":"KETER","rarity":4,"where":"Schwere Zone","text":"Halb verwest und trotzdem schlecht gelaunt. Steht nach jedem Tod wieder auf und ist danach schneller."},
	&"scp_106":{"name":"106 · Der Teer-Opa","class":"KETER","rarity":4,"where":"Kommt durch die Wand","text":"Ein gebückter alter Mann, bis über die Ohren im Teer. Türen sind ihm egal, Wände auch. Wen er greift, der wacht woanders wieder auf. Dagegen kommen die Ghostbusters."},
	&"scp_610":{"name":"610 · Der Fleischmensch","class":"KETER","rarity":3,"where":"Selten allein","text":"War einmal ein Mensch. Sehr langsam, aber eine Berührung genügt, und kurz darauf steht dort noch einer. Dagegen kommt Last to Fall."},
	&"scp_035":{"name":"035 · Die Maske","class":"KETER","rarity":4,"where":"Liegt irgendwo herum und sieht nützlich aus","text":"Tarnt sich als Verband, Ausweis oder Geld und lacht. Nach jedem Lachen liegt sie woanders. Wer sie aufhebt, setzt sie auf."},
	&"scp_966":{"name":"966 · Der Unsichtbare","class":"EUCLID","rarity":3,"where":"Im Dunkeln, direkt vor dir","text":"Lang, dünn, der Kopf längs gespalten. Nur im Lichtkegel zu sehen, sonst erst einen Meter vor deinem Gesicht."},
	&"scp_3812":{"name":"3812 · Der Fehler","class":"KETER","rarity":5,"where":"Da, wo etwas fehlt","text":"Eine Gestalt, die fehlt. In ihrer Nähe stimmt nichts: Licht, Räume und Schwerkraft sind nur noch Vorschläge."},
	&"scp_939":{"name":"939 · Das Rudel","class":"KETER","rarity":4,"where":"Dort, wo jemand um Hilfe ruft","text":"Blinde Jäger mit gestohlenen Stimmen. Hören Schritte, Schüsse und Gerede. Geh in die Hocke und halt den Mund."},
	&"scp_457":{"name":"457 · Der Brennende","class":"EUCLID","rarity":3,"where":"Dort, wo es brennt","text":"Verkohlt bis auf die Knochen, und trotzdem geht das Feuer nicht aus. Jeder, der daran stirbt, macht es größer. Dagegen kommen die Fire Eaters."},
	&"scp_009":{"name":"009 · Das rote Eis","class":"EUCLID","rarity":3,"where":"Breitet sich über die Gänge aus","text":"Der erste, der es angefasst hat, steht immer noch da. Von ihm aus wächst das Eis Feld für Feld. Nicht stehen bleiben. Dagegen kommt Winter Wonderland."},
	&"scp_217":{"name":"217 · Die Aufgezogenen","class":"KETER","rarity":4,"where":"Dort, wo es tickt","text":"Menschen, in denen ein Uhrwerk gewachsen ist. Laufen nur, solange sich der Schlüssel im Rücken dreht. Ein Treffer steckt an, Verbandszeug hilft. Dagegen kommt E.F.N.O.G.L.P., und die Church of the Broken God will sie beschützen."},
	&"scp_066":{"name":"066 · Das Knäuel","class":"EUCLID","rarity":3,"where":"Rollt einem hinterher","text":"Garn, Haare, Zähne. Fragt ständig nach Eric. Kommt es zu nah, spielt es Musik, bis du nichts mehr hörst und alle anderen wissen, wo du bist. Dagegen kommen die Savage Beasts."},
	&"scp_250":{"name":"250 · Das Skelett","class":"EUCLID","rarity":4,"where":"Schwere Zone","text":"Ein Raubsaurier aus Knochen, Gips und Museumsdraht. Türen halten ihn keine Sekunde auf. Dagegen kommen die Clever Girls."},
	&"scp_822":{"name":"822 · Der Minenkaktus","class":"EUCLID","rarity":3,"where":"In den Gängen, kniehoch","text":"Wächst aus dem letzten Gärtner und streut Ableger. Wer daran vorbeirennt, wird gesprengt. Schleichen oder aus der Ferne schießen. Dagegen kommen die Gardeners."},
	&"scp_008":{"name":"008 · Die Erwachten","class":"EUCLID","rarity":3,"where":"Bei den Toten, bis sie keine mehr sind","text":"Drei Tage tot und immer noch hungrig. Wer daran stirbt, steht wieder auf. Ein Biss bringt Fieber, Verbandszeug hilft. Dagegen kommen die Plague Tamers."},
	&"scp_1360":{"name":"1360 · Der Androide","class":"EUCLID","rarity":4,"where":"Läuft Patrouille, die ihm keiner aufgetragen hat","text":"Verkaufsmodell von Anderson Robotics, ohne Gesicht und mit Klingen in den Fingern. Flickt sich selbst, wenn man ihn in Ruhe lässt. Dagegen kommen Asimov's Lawbringers, und Anderson will ihn zurück."},
	&"scp_3199":{"name":"3199 · Die Brut","class":"KETER","rarity":4,"where":"Schwere Zone und überall, wo Eier liegen","text":"Halb Mensch, halb Geflügel. Ist gerade keiner zum Fressen da, würgt es ein Ei heraus. Zerstör die Eier, sonst sind es bald mehr. Dagegen kommen die Green Stags."},
	&"scp_990":{"name":"990 · Der Traummann","class":"KETER","rarity":5,"where":"Steht da, als hätte er auf dich gewartet","text":"Schläft und lächelt. Schau ihn nicht an. Im Traum sind Ausgänge, die es nicht gibt, und du wachst woanders auf. Beim dritten Mal dreht er den Kopf. Dagegen kommt The Dream Team."},
	&"scp_2521":{"name":"2521 · Der Lauscher","class":"KETER","rarity":5,"where":"Kommt, wenn man zu viel redet","text":"Besteht aus Ohren. Wer im Voice-Chat nicht aufhört, wird abgeholt. Schweigen hält ihn auf."},
	&"scp_049":{"name":"049 · Der Arzt","class":"EUCLID","rarity":4,"where":"Bei den Toten","text":"Ein Pestarzt mit Robe, Hut und Schnabelmaske, dazu Säge und Nadeln. Eine Berührung tötet. Danach näht er einen wieder zusammen, und man arbeitet für ihn."},
	&"scp_1471":{"name":"1471 · Der Begleiter","class":"EUCLID","rarity":4,"where":"Auf den Fotos in deinem Handy","text":"Steht auf jedem neuen Foto etwas näher hinter dir. Dreh dich schnell um. Es mag nicht, wenn man hinsieht."},
	&"scp_087":{"name":"087 · Das Treppenhaus","class":"EUCLID","rarity":4,"where":"Unter einer Luke in der schweren Zone","text":"Führt nach unten. Je tiefer, desto besser die Beute und desto dunkler. Ein Ende hat noch niemand gemeldet. Dagegen kommen die Mole Rats.","show":"prop","prop":"luke"},
	&"scp_087_1":{"name":"087-1 · Das Unten","class":"EUCLID","rarity":5,"where":"Tief im Treppenhaus","text":"Ein Gesicht, so breit wie der Gang. Zieht sich auf Händen die Stufen herauf. Im Licht hält es an.","model":"087"},
	&"scp_079":{"name":"079 · Der Rechner","class":"EUCLID","rarity":4,"where":"Rechnerkern in der leichten Zone","text":"Sperrt Türen, löscht das Licht, verpfeift dich an die Wachen und lässt die Tesla-Tore zünden, wenn du darin stehst. Hat einen Stecker. Dagegen kommt Skynet.","show":"prop","prop":"rechner"},
	&"scp_914":{"name":"914 · Das Uhrwerk","class":"SAFE","rarity":4,"where":"Uhrwerk in der leichten Zone","text":"Links hinein, rechts heraus. Der Regler geht von SEHR GROB bis SEHR FEIN. Fein macht Dinge meistens besser, sehr fein macht sie manchmal zu etwas anderem.","show":"prop","prop":"uhrwerk"},
	&"scp_131":{"name":"131 · Die Äuglein","class":"SAFE","rarity":3,"where":"Laufen einem hinterher","text":"Zwei harmlose Schneckenhäuser mit je einem großen Auge. Blinzeln nie und starren 173 nieder. Bitte nicht darauf treten."},
	&"scp_018":{"name":"018 · Irrer Flummi","class":"EUCLID","rarity":4,"where":"Seltenes Fundstück in der Anlage","text":"Wird mit jedem Abpraller schneller und springt auf Leute los. Am Ende explodiert er. Werfen, Tür zu, zählen.","show":"relic"},
}

static var _all := {}

## Wer sonst noch in der Anlage ist: Personal, Einheiten, fremde Gruppen und der O5-Rat (facility/teams.gd, facility/dossier.gd)
const STAFF := {
	"Wache":{"text":"Sicherheitsdienst der Anlage. Bringt Forscher hinaus, stößt Häftlinge um und führt sie am Seil ab. Schießt erst, wenn man auf sie schießt oder sie einen Mord sehen.","life":110,"rarity":1,"where":"Überall in der Anlage","guns":[&"police_smg",&"pistol",&"pump_shotgun",&"light_carbine"],"look":{"seed":5}},
	"Forscher":{"text":"Kennt jeden Gang, aber keine Waffe von nahem. Versteckt sich, sucht Wachen oder legt die Hebel um. Trägt manchmal einen Ausweis.","life":80,"rarity":1,"where":"Büros und Labore","guns":[],"look":{"seed":12}},
	"D-Klasse":{"text":"Häftlinge in Orange. Jeder will raus, keiner kennt den Weg. Manche schließen sich dir an, wenn sie dir trauen.","life":85,"rarity":1,"where":"D-Klasse-Trakt und alles, was offen steht","guns":[],"look":{"outfit":{&"shirt":&"d_shirt",&"pants":&"d_pants"},"seed":21}},
}
static var _teams := {}


static func teams() -> Dictionary:
	if not _teams.is_empty():
		return _teams
	var Teams := load("res://facility/teams.gd")
	var Dossier := load("res://facility/dossier.gd")
	for title: String in STAFF:
		var row: Dictionary = STAFF[title].duplicate()
		row.merge({"group":8,"name":title,"title":title,"emblem":98 if title!="D-Klasse" else -1,"loot":[]})
		_teams[StringName("team_"+title)] = row
	for part: Array in [[Teams.UNITS,9,"Kommt nach einem Ausbruch durch einen der Eingänge"],[Teams.GROUPS,10,"Dringt manchmal in die Anlage ein"],[Teams.COUNCIL,11,"Im Ratsbunker, etwa in einem von zwanzig Durchgängen"]]:
		for row: Dictionary in part[0]:
			_teams[StringName("team_"+str(row.name))] = {"group":part[1],"name":"%s · %s" % [row.code,row.name] if row.has("code") else str(row.name),"title":str(row.name),"life":int(row.life),"rarity":int(row.get("tier",3))+2,
				"where":part[2],"text":str(row.text),"guns":row.guns.filter(func(gun): return Catalog.WEAPONS.has(gun)),"loot":[],"emblem":int(Dossier.of(str(row.name)).emblem),"look":{}}
	return _teams


static func team_progress() -> Vector2i:
	return Vector2i(teams().keys().filter(seen).size(),teams().size())


## Alle Gegner in Anzeigereihenfolge: Kennung -> Eintrag. Die seltenen Bosse kommen aus bosses.gd.
static func people() -> Dictionary:
	if not _all.is_empty():
		return _all
	for group in GROUPS.size():
		for id: StringName in PEOPLE:
			if int(PEOPLE[id].group)==group:
				_all[id] = PEOPLE[id]
		if group==5:
			var Canal := load("res://canal_people.gd")
			for id: StringName in Canal.KINDS:
				var row: Dictionary = Canal.KINDS[id]
				_all[id] = {"group":5,"name":row.name,"life":row.life,"rarity":row.rarity,"where":row.where,"text":row.text,"look":{"canal":true},"guns":[],"loot":Canal.drops(id)}
		if group==3:
			for who: StringName in Bosses.PEOPLE:
				var boss: Dictionary = Bosses.PEOPLE[who]
				_all[StringName("boss_"+str(who))] = {"group":3,"name":boss.name,"life":boss.health,"rarity":5,"where":"%s · eines der Viertel, wechselnd" % boss.crew,
					"text":"%s. „%s“" % [boss.title,boss.lines[0]],"look":{"merchant":who},"guns":[boss.gun],
					"loot":[[StringName("trophy_"+str(who)),100],[&"cash_bundle",100],[&"gold_ingot",100],[&"gold_watch",20],[&"watch",12]]}
	return _all


static func entry(id: StringName) -> Dictionary:
	if ANOMALIES.has(bare(id)):
		var row: Dictionary = ANOMALIES[bare(id)].duplicate()
		row.merge({"group":7,"life":0,"look":{},"guns":[],"loot":[]})
		return row
	if String(bare(id)).begins_with("team_"):
		return teams().get(bare(id),{})
	return people().get(bare(id),CIVILIANS.get(bare(id),{}))


static func bare(id: StringName) -> StringName:
	return StringName(String(id).trim_prefix(PREFIX))


static func picture_id(id: StringName) -> StringName:
	return StringName(PREFIX+String(id))


static func is_enemy(id: StringName) -> bool:
	return String(id).begins_with(PREFIX)


## Mögliche Beute: [Gegenstand, Prozent, wahr = irgendeiner aus dieser Art]. Munition gehört zu jeder Waffe.
static func loot(id: StringName) -> Array:
	var who := entry(id)
	var result := []
	var guns: Array = who.get("guns",[])
	var rounds := {}
	for gun: StringName in guns:
		result.append([gun,roundi(100.0/guns.size())])
		var kind: StringName = Catalog.weapon(gun).ammo
		rounds[kind] = int(rounds.get(kind,0))+roundi(100.0/guns.size())
	for kind in rounds:
		result.append([kind,mini(100,rounds[kind])])
	result.append_array(who.get("loot",[]))
	return result


## „watch“ steht für irgendeine Armbanduhr zum Anziehen.
static func watches() -> Array:
	return Outfits.list(&"watch").filter(func(id): return id!=&"" and not Outfits.ITEMS[id].has("friend"))


## Hatte man den Gegenstand schon einmal?
static func had(item: StringName) -> bool:
	if item==&"watch":
		return watches().any(func(id): return Book.found(id))
	return Book.found(item) or Book.found(Outfits.ITEMS.get(item,{}).get("old",&""))


# ---------------------------------------------------------------- Besiegt und gesehen (liegt im Spielstand, siehe encyclopedia.gd)

static var _beaten := {}
## Zivilisten, denen man schon begegnet ist
static var _seen := {}


static func count(id: StringName) -> int:
	return int(_beaten.get(String(bare(id)),0))


## Zählt einen Sieg. true = zum ersten Mal.
static func beat(id: StringName) -> bool:
	if not people().has(id):
		return false
	var before := count(id)
	_beaten[String(id)] = before+1
	return before==0


static func seen(id: StringName) -> bool:
	return _seen.has(String(bare(id)))


## Einem Zivilisten zum ersten Mal begegnet? true = neu.
static func meet(id: StringName) -> bool:
	if not (CIVILIANS.has(id) or ANOMALIES.has(id) or teams().has(id)) or seen(id):
		return false
	_seen[String(id)] = true
	return true


## War man schon in der Anlage? Vorher zeigt die Enzyklopädie den Reiter nur als ???.
static func site_known() -> bool:
	return _seen.has(SITE) or ANOMALIES.keys().any(seen)


## true = zum ersten Mal dort
static func visit_site() -> bool:
	if _seen.has(SITE):
		return false
	_seen[SITE] = true
	return true


static func scp_progress() -> Vector2i:
	return Vector2i(ANOMALIES.keys().filter(seen).size(),ANOMALIES.size())


## /enzyklopädie max: alles gefunden, besiegt und gesehen
static func complete() -> void:
	for id in Book.all():
		if preload("res://vehicle_parts.gd").PARTS.has(id):
			for level in range(1,6):
				Book._found[String(preload("res://vehicle_parts.gd").id_for(id,level))] = true
		else:
			Book._found[String(id)] = true
	for id in people():
		_beaten[String(id)] = maxi(1,count(id))
	for id in CIVILIANS.keys()+ANOMALIES.keys()+teams().keys():
		_seen[String(id)] = true
	_seen[SITE] = true


static func civil_progress() -> Vector2i:
	return Vector2i(CIVILIANS.keys().filter(seen).size(),CIVILIANS.size())


static func progress() -> Vector2i:
	return Vector2i(people().keys().filter(func(id): return count(id)>0).size(),people().size())


# ---------------------------------------------------------------- Erkennen (Host)

## Zu welchem Eintrag gehört diese Figur? &"" = kein Gegner.
static func kind_of(actor: Node3D, world: Node3D) -> StringName:
	var dress: String = actor.response_uniform
	if dress=="kranich":
		return &"kranich"
	if actor.has_meta("boss"):
		var index := int(actor.get_meta("gang",-1))
		if index>=0 and index<world.gangs.areas.size():
			var boss: Dictionary = world.gangs.areas[index].get("boss",{})
			if boss.has("id"):
				return StringName("boss_"+str(boss.id))
		return &"boss"
	if actor.has_meta("ghost"):
		return &"ghost"
	if actor.has_meta("psycho"):
		return &"psycho"
	if actor.has_meta("extra"):
		var kind: StringName = world.extras.all.get(actor.get_meta("extra"),{}).get("kind",&"")
		if kind in [&"crooked",&"bodyguard"] or actor.has_meta("villain"):
			return kind
		if kind==&"gang_double":
			return &""
	if dress in ["swat_shield","swat_medic","fbi","military","mafia","office_guard","office_supervisor","security"]:
		return StringName(dress)
	if actor.has_meta("gang"):
		return &"officer" if actor.uniform else &"member"
	if actor.has_meta("stash_guard"):
		return &"armored_guard" if actor.has_meta("armor") else &"stash_guard"
	if dress=="swat":
		return &"swat"
	if actor.uniform and dress in ["","police"]:
		return &"officer"
	if str(actor.profile.get("description",""))=="Casino-Sicherheitsdienst":
		return &"security"
	return &""


## Zu welchem Zivilisten-Eintrag gehört diese Figur? &"" = keiner (Gegner, Händler, Auftragspersonen).
static func civil_kind(actor: Node3D, world: Node3D) -> StringName:
	if actor.has_meta("extra"):
		var kind: StringName = world.extras.all.get(actor.get_meta("extra"),{}).get("kind",&"")
		return {&"alley":&"gasse",&"under":&"unterstadt"}.get(kind,kind if CIVILIANS.has(kind) else &"")
	if actor.profile.has("merchant") or actor.has_meta("shady_dealer") or actor.has_meta("casino_owner") or preload("res://county_quests.gd").protected(actor):
		return &""
	if actor.response_uniform in ["medic","fire"]:
		return StringName(actor.response_uniform)
	if kind_of(actor,world)!=&"" or actor.uniform or actor.response_uniform!="":
		return &""
	return &"kassierer" if actor.has_meta("cashier") else &"bewohner"


# ---------------------------------------------------------------- Modell

static func model(root: Node3D, id: StringName) -> Node3D:
	var who := entry(id)
	if ANOMALIES.has(bare(id)):
		return _anomaly(root,bare(id),who)
	var look: Dictionary = who.look
	var body := preload("res://crew_model.gd").new()
	root.add_child(body)
	var seed_value := int(look.get("seed",hash(String(bare(id)))%97))
	var face: Dictionary = preload("res://county_profiles.gd").appearance(seed_value)
	face["detail_seed"] = absi(seed_value*31+7)
	if look.has("sets"):
		face = Looks.mix(look.sets,seed_value,Color(look.tint))
	elif look.get("canal",false):
		var row: Dictionary = load("res://canal_people.gd").KINDS[bare(id)]
		face = Looks.mix(row.sets,seed_value,Color(row.tint))
		if row.has("skin"):
			face.tints.skin = row.skin
	elif look.has("face"):
		face = look.face.duplicate()
	elif look.has("merchant"):
		face = {"merchant":look.merchant,"cut":2}
	var dress: String = look.get("uniform","")
	var coat := Color(look.get("color",{"security":"#364954","military":"#566349","swat_shield":"#0e0f11","swat_medic":"#9c1c1c","swat":"#303740","mafia":"#28282d","fbi":"#141d2b","ghost":"#0d0e10"}.get(dress,"#354e75" if look.get("police",false) else "#3a3f45")))
	body.build(coat,look.get("police",false),dress,face)
	if look.get("kit",false):
		var Villains := load("res://county_villains.gd")
		Villains.dress(body,bare(id))
		if Villains.KINDS[bare(id)].tool!=&"":
			body.set_carried_item(Villains.KINDS[bare(id)].tool)
	if look.get("canal",false):
		var Canal := load("res://canal_people.gd")
		Canal.dress(body,bare(id))
		if Canal.KINDS[bare(id)].get("tool",&"")!=&"":
			body.set_carried_item(Canal.KINDS[bare(id)].tool)
	if who.has("title"):
		load("res://facility/kits.gd").dress(body,who.title)
	if look.has("outfit"):
		body.set_outfit(look.outfit,look.get("dyes",{}))
	var guns: Array = who.get("guns",[])
	for i in 8:
		body.animate(0.15,Vector2.ZERO,true,0.0,0.0,0.0,int(not guns.is_empty()),0.0,guns[0] if not guns.is_empty() else &"",0.0)
	for part: GeometryInstance3D in body.find_children("*","GeometryInstance3D",true,false):
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or part is Label3D:
			part.hide()
	return body


static func _anomaly(root: Node3D, id: StringName, who: Dictionary) -> Node3D:
	match who.get("show",""):
		"relic":
			load("res://facility/relics.gd").model(root,&"flummi")
			return root
		"prop":
			return load("res://facility/build.gd").exhibit(root,who.prop)
	var beast: Node3D = load("res://facility/beast.gd").new()
	root.add_child(beast)
	beast.build(who.get("model",String(id).trim_prefix("scp_")),[0.3,2.0])
	beast.show_off()
	return beast
