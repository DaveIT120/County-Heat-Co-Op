extends RefCounted
## Wer in der Anlage auftauchen kann (crew.gd). Jede Zeile hat eine Seltenheit: 0 häufig, 1 ungewöhnlich, 2 selten, 3 legendär.
##
## QUELLE UND LIZENZ: Namen, Kennungen und Einsatzgebiete der Task Forces und Gruppen stammen aus dem SCP-Wiki
## (scp-wiki.wikidot.com/task-forces und /groups-of-interest, viele Autorinnen und Autoren) und stehen unter CC BY-SA 3.0
## (creativecommons.org/licenses/by-sa/3.0). Diese Datei steht deshalb ebenfalls unter CC BY-SA 3.0.
## Beschreibungen, Ausrüstung, Aussehen und Werte sind eigene Entwürfe. Kreaturen: siehe OBJECTS.

const ODDS := [58.0,28.0,11.0,3.0]
const RARITY := ["häufig","ungewöhnlich","selten","legendär"]
## Einheiten der Stiftung
const UNITS := [
	{"code":"Alpha-1","name":"Red Right Hand","tier":3,"text":"Leibwache des O5-Rats. Fragt nicht, zielt nicht zweimal.","sets":["h_visier","b_swat"],"tint":"#7a1016","guns":[&"burst_carbine",&"silent_rifle"],"life":260,"speed":4.4,"count":[3,4],"traits":["elite","blend"]},
	{"code":"Alpha-4","name":"Pony Express","tier":0,"text":"Fängt verdächtige Post ab. Kommt als Paketboten verkleidet.","sets":["h_haube","b_daune"],"tint":"#4b2a86","guns":[&"pdw",&"compact_pistol"],"life":120,"speed":4.6,"count":[4,5],"traits":["still"]},
	{"code":"Alpha-9","name":"Last Hope","tier":2,"text":"Nimmt eigene Anomalien mit in den Einsatz.","sets":["h_zopf","b_swat"],"tint":"#5a35a8","guns":[&"light_carbine"],"life":170,"speed":4.2,"count":[3,4],"traits":["psi","unsterblich"]},
	{"code":"Beta-1","name":"Cauterizers","tier":1,"text":"Jagt Verräter und Spitzel im eigenen Haus.","sets":["h_silber","b_mantel"],"tint":"#8a4fd0","guns":[&"heavy_pistol",&"quiet_smg"],"life":140,"speed":4.2,"count":[4,5],"traits":["still"]},
	{"code":"Beta-2","name":"Bayou Boys","tier":0,"text":"Sumpfleute aus Louisiana. Flinten und Gummistiefel.","sets":["h_veteran","b_tank"],"tint":"#b0187a","guns":[&"pump_shotgun",&"lever_rifle"],"life":140,"speed":3.9,"count":[4,6],"traits":[]},
	{"code":"Beta-4","name":"Castaways","tier":0,"text":"Fängt Tiere, die es nicht geben dürfte.","sets":["h_tuch","b_swat"],"tint":"#c8322a","guns":[&"bolt_rifle",&"pump_shotgun"],"life":130,"speed":4.1,"count":[4,5],"traits":["zap"]},
	{"code":"Beta-7","name":"Maz Hatters","tier":0,"text":"Seuchen, Gift, Strahlung. Volle Schutzanzüge.","sets":["h_gas","b_daune"],"tint":"#c02a1e","guns":[&"police_smg",&"light_carbine"],"life":150,"speed":3.8,"count":[4,6],"traits":["gas","maske"]},
	{"code":"Beta-777","name":"Hecate's Spear","tier":2,"text":"Rituale und Gegenzauber.","sets":["m_contessa","b_mantel"],"tint":"#b5631a","guns":[&"marksman_rifle"],"life":150,"speed":4.0,"count":[3,4],"traits":["psi"]},
	{"code":"Gamma-4","name":"Blondebeard's Crew","tier":2,"text":"Fünf Mann für Mond und Vakuum.","sets":["m_taucher","b_daune"],"tint":"#c98018","guns":[&"bullpup_rifle"],"life":190,"speed":3.4,"count":[5,5],"traits":["maske"]},
	{"code":"Gamma-4","name":"Green Stags","tier":0,"text":"Fährtenleser für Wald und Wildnis.","sets":["m_treibjagd","b_kutte"],"tint":"#8f7a12","guns":[&"bolt_rifle",&"crossbow"],"life":130,"speed":4.4,"count":[4,5],"traits":["weit","still"]},
	{"code":"Gamma-5","name":"Red Herrings","tier":0,"text":"Löscht Erinnerungen. Auch deine.","sets":["h_dame","b_anzug"],"tint":"#7bb51e","guns":[&"quiet_smg",&"pistol"],"life":110,"speed":4.2,"count":[4,5],"traits":["gas","still"]},
	{"code":"Gamma-6","name":"Deep Feeders","tier":1,"text":"Tiefseeleute mit schweren Helmen.","sets":["m_taucher","b_swat"],"tint":"#3f7a24","guns":[&"crossbow",&"auto_shotgun"],"life":200,"speed":3.3,"count":[3,5],"traits":["maske"]},
	{"code":"Gamma-13","name":"Asimov's Lawbringers","tier":1,"text":"Beschlagnahmt Maschinen und Androiden.","sets":["h_visier","b_swat"],"tint":"#1f8a5a","guns":[&"burst_carbine"],"life":150,"speed":4.2,"count":[4,5],"traits":["zap"]},
	{"code":"Delta-4","name":"Minutemen","tier":0,"text":"Schnell da, viele Leute, sperrt alles ab.","sets":["h_swat","b_swat"],"tint":"#22a070","guns":[&"light_carbine",&"full_rifle"],"life":110,"speed":4.5,"count":[6,8],"traits":[]},
	{"code":"Delta-5","name":"Front Runners","tier":1,"text":"Verdeckte Zelle, die immer zuerst da ist.","sets":["h_haube","b_leder"],"tint":"#1f8aa0","guns":[&"vector_smg",&"pdw"],"life":120,"speed":5.2,"count":[4,5],"traits":["flink"]},
	{"code":"Delta-14","name":"Winter Wonderland","tier":1,"text":"Einsätze bei Minusgraden.","sets":["m_frost","b_daune"],"tint":"#2fa8c0","guns":[&"battle_rifle"],"life":160,"speed":3.9,"count":[4,5],"traits":["kaelte"]},
	{"code":"Delta-45","name":"Rolling Thunder","tier":1,"text":"Luftunterstützung, diesmal zu Fuß und mit Raketen.","sets":["h_visier","b_swat"],"tint":"#1f86c8","guns":[&"light_mg",&"burst_carbine"],"life":150,"speed":3.9,"count":[4,5],"traits":["granate"]},
	{"code":"Epsilon-6","name":"Village Idiots","tier":0,"text":"Zuständig für Dörfer und Vorstädte. Mistgabeln inklusive.","sets":["m_beton","b_weste"],"tint":"#1c3f96","guns":[&"double_shotgun",&"lever_rifle"],"life":130,"speed":4.0,"count":[5,7],"traits":[]},
	{"code":"Epsilon-7","name":"Forget Me Nots","tier":1,"text":"Stört die Forschung an Erinnerungsdrogen.","sets":["m_zahnarzt","b_mantel"],"tint":"#8f97e0","guns":[&"quiet_smg"],"life":120,"speed":4.1,"count":[4,5],"traits":["gas","still"]},
	{"code":"Epsilon-9","name":"Fire Eaters","tier":1,"text":"Alles mit Flammen.","sets":["h_brand","b_swat"],"tint":"#b48ae0","guns":[&"pump_shotgun",&"auto_shotgun"],"life":190,"speed":3.7,"count":[3,5],"traits":["feuer","maske"]},
	{"code":"Epsilon-11","name":"Nine-Tailed Fox","tier":0,"text":"Die Hauseinheit für Ausbrüche. Neun Mann, drei Trupps.","sets":["h_visier","b_swat"],"tint":"#c07a2a","guns":[&"bullpup_smg",&"light_carbine"],"life":160,"speed":4.4,"count":[6,9],"traits":["blend","sanitaeter"]},
	{"code":"Epsilon-13","name":"Manifest Destiny","tier":1,"text":"Erkundet Gegenden ohne Karte.","sets":["h_veteran","b_leder"],"tint":"#a868d8","guns":[&"full_rifle"],"life":140,"speed":4.4,"count":[4,5],"traits":["licht"]},
	{"code":"Zeta-9","name":"Mole Rats","tier":0,"text":"Tunnel, Keller, Enge.","sets":["h_swat","b_swat"],"tint":"#c07ad0","guns":[&"sawed_shotgun",&"machine_pistol"],"life":150,"speed":4.3,"count":[4,6],"traits":["licht"]},
	{"code":"Eta-4","name":"Begone Thoth","tier":2,"text":"Kluge Seevögel. Wirklich.","sets":["m_ratten","b_pelz"],"tint":"#d88a80","guns":[&"pdw"],"life":80,"speed":5.6,"count":[5,7],"traits":["flink"]},
	{"code":"Eta-5","name":"Jäeger Bombers","tier":2,"text":"Gebaut gegen Gegner über dreißig Meter.","sets":["h_eisen","b_swat"],"tint":"#d8707a","guns":[&"anti_rifle",&"light_mg"],"life":220,"speed":3.3,"count":[3,4],"traits":["schwer","granate"]},
	{"code":"Eta-10","name":"See No Evil","tier":1,"text":"Sieht nie direkt hin, nur über Kamera.","sets":["h_binden","b_swat"],"tint":"#dca070","guns":[&"light_carbine"],"life":150,"speed":4.1,"count":[4,5],"traits":["maske","blend"]},
	{"code":"Eta-11","name":"Savage Beasts","tier":1,"text":"Klang und Musik als Waffe.","sets":["h_irokese","b_kutte"],"tint":"#d8a060","guns":[&"drum_shotgun",&"machine_pistol"],"life":150,"speed":4.6,"count":[4,5],"traits":["psi"]},
	{"code":"Eta-77","name":"Spheres Within Spheres","tier":2,"text":"Fünfzehn Leute gegen angriffslustige Religionen.","sets":["h_haube","b_kutte"],"tint":"#d8c070","guns":[&"battle_rifle"],"life":170,"speed":4.0,"count":[5,6],"traits":["psi"]},
	{"code":"Theta-4","name":"Gardeners","tier":0,"text":"Pflanzen, die zurückbeißen.","sets":["m_imkerin","b_weste"],"tint":"#a8d050","guns":[&"pump_shotgun"],"life":140,"speed":3.9,"count":[4,5],"traits":["feuer","maske"]},
	{"code":"Theta-5","name":"The Bigger Boat","tier":1,"text":"Sie wollten ein größeres Boot. Jetzt haben sie eins.","sets":["m_taucher","b_daune"],"tint":"#9ad890","guns":[&"light_mg",&"crossbow"],"life":170,"speed":3.8,"count":[4,5],"traits":["schwer"]},
	{"code":"Theta-90","name":"Angle Grinders","tier":2,"text":"Räume, die nicht aufgehen.","sets":["m_schrott","b_swat"],"tint":"#80e0b0","guns":[&"burst_carbine"],"life":150,"speed":4.2,"count":[4,5],"traits":["spuk"]},
	{"code":"Iota-10","name":"Damn Feds","tier":0,"text":"Getarnt als Behörde. Mit echten Ausweisen.","sets":["h_pate","b_anzug"],"tint":"#a8d8d0","guns":[&"pistol",&"police_smg"],"life":110,"speed":4.2,"count":[4,6],"traits":[]},
	{"code":"Kappa-10","name":"Skynet","tier":2,"text":"Künstliche Agenten in Blech.","sets":["r_wache"],"tint":"#3f7ad8","guns":[&"machine_pistol"],"life":300,"speed":3.4,"count":[3,4],"traits":["robot"]},
	{"code":"Lambda-5","name":"White Rabbits","tier":2,"text":"Zu Hause in Wirklichkeiten, die keinen Sinn ergeben.","sets":["h_visier","b_pelz"],"tint":"#4aa0e8","guns":[&"vector_smg"],"life":150,"speed":5.0,"count":[4,5],"traits":["spuk","flink"]},
	{"code":"Lambda-14","name":"One Star Reviewers","tier":1,"text":"Prüft verfluchte Läden. Ein Stern.","sets":["h_moni","b_samt"],"tint":"#28a8d8","guns":[&"compact_pistol",&"pdw"],"life":110,"speed":4.3,"count":[4,5],"traits":[]},
	{"code":"Mu-0","name":"Maxwell's Demons","tier":2,"text":"Dämonen, dienstlich.","sets":["h_schaedel","b_mantel"],"tint":"#50c0c8","guns":[&"sawed_shotgun"],"life":180,"speed":4.1,"count":[3,5],"traits":["feuer","psi"]},
	{"code":"Mu-13","name":"Ghostbusters","tier":1,"text":"Alles, was durch Wände geht.","sets":["m_napalm","b_weste"],"tint":"#38d890","guns":[&"prod",&"light_carbine"],"life":150,"speed":4.0,"count":[4,4],"traits":["zap"]},
	{"code":"Nu-7","name":"Hammer Down","tier":1,"text":"Das Bataillon mit Panzern. Wenn sonst nichts hilft.","sets":["h_visier","b_swat"],"tint":"#30c088","guns":[&"light_mg",&"full_rifle"],"life":230,"speed":3.5,"count":[6,9],"traits":["schwer","granate","schild"]},
	{"code":"Xi-8","name":"Last to Fall","tier":2,"text":"Kämpft seit Jahren gegen lebendes Fleisch.","sets":["h_stahl","b_swat"],"tint":"#80c850","guns":[&"light_mg",&"auto_shotgun"],"life":240,"speed":3.7,"count":[5,7],"traits":["feuer","schwer"]},
	{"code":"Omicron Rho","name":"The Dream Team","tier":3,"text":"Kommt, wenn du blinzelst.","sets":["m_puppe","b_smoking"],"tint":"#a0d820","guns":[&"quiet_smg"],"life":140,"speed":4.4,"count":[3,4],"traits":["psi","spuk"]},
	{"code":"Pi-1","name":"City Slickers","tier":0,"text":"Großstadtleute, New York.","sets":["h_grinsen","b_leder"],"tint":"#d8b828","guns":[&"police_smg",&"pump_shotgun"],"life":120,"speed":4.5,"count":[4,6],"traits":["flink"]},
	{"code":"Rho-1","name":"The Professors","tier":1,"text":"Akademiker mit Schrotflinte.","sets":["m_blattgold","b_samt"],"tint":"#d89028","guns":[&"double_shotgun",&"pistol"],"life":110,"speed":3.9,"count":[4,5],"traits":[]},
	{"code":"Rho-9","name":"Technical Support","tier":0,"text":"Haben Sie es schon aus- und eingeschaltet?","sets":["m_napalm","b_weste"],"tint":"#e07828","guns":[&"pdw",&"compact_pistol"],"life":110,"speed":4.1,"count":[4,5],"traits":["zap","licht"]},
	{"code":"Sigma-3","name":"Bibliographers","tier":1,"text":"Sammelt Wissen, das keiner haben soll.","sets":["m_splitter","b_mantel"],"tint":"#d83a30","guns":[&"quiet_smg"],"life":120,"speed":4.2,"count":[3,5],"traits":["still"]},
	{"code":"Sigma-9","name":"Valkyries","tier":1,"text":"Luftlandetrupp.","sets":["h_visier","b_swat"],"tint":"#e02a8a","guns":[&"burst_carbine",&"marksman_rifle"],"life":150,"speed":4.9,"count":[4,5],"traits":["flink","sanitaeter"]},
	{"code":"Sigma-66","name":"Sixteen Tons","tier":1,"text":"Gefangene anderer Gruppen, die sich freidienen.","sets":["h_klappe","b_tank"],"tint":"#9a4ad0","guns":[&"full_rifle",&"sawed_shotgun"],"life":170,"speed":4.2,"count":[5,7],"traits":[]},
	{"code":"Tau-5","name":"Samsara","tier":3,"text":"Vier Klone aus einem toten Gott. Stehen wieder auf.","sets":["h_eisen","b_swat"],"tint":"#7a40c0","guns":[&"minigun",&"burst_carbine"],"life":280,"speed":3.9,"count":[4,4],"traits":["unsterblich","psi"]},
	{"code":"Rēsh-1","name":"Seat of Consciousness","tier":3,"text":"Untersteht nur dem Administrator.","sets":["h_silber","b_smoking"],"tint":"#4a22b8","guns":[&"silent_rifle"],"life":240,"speed":4.3,"count":[3,4],"traits":["elite","psi","still"]},
	{"code":"Upsilon-4","name":"Sugar Pill","tier":0,"text":"Seuchen im Kopf und im Körper.","sets":["m_zahnarzt","b_daune"],"tint":"#2a4ae0","guns":[&"police_smg"],"life":120,"speed":4.0,"count":[4,5],"traits":["sanitaeter","gas"]},
	{"code":"Upsilon-11","name":"Avalon's Wake","tier":2,"text":"Verteidigt Anlagen gegen Überfälle.","sets":["m_shogun","b_swat"],"tint":"#1f88b0","guns":[&"battle_rifle",&"light_mg"],"life":210,"speed":3.8,"count":[4,6],"traits":["schild"]},
	{"code":"Upsilon-23","name":"Art Critics","tier":1,"text":"Kunst, die tötet. Sie finden sie schlecht.","sets":["m_disko","b_samt"],"tint":"#1a8a9a","guns":[&"compact_pistol",&"vector_smg"],"life":120,"speed":4.3,"count":[4,5],"traits":[]},
	{"code":"Phi-2","name":"Clever Girls","tier":1,"text":"Urzeitliches. Vor allem mit Zähnen.","sets":["m_treibjagd","b_weste"],"tint":"#28a070","guns":[&"marksman_rifle",&"auto_shotgun"],"life":140,"speed":4.7,"count":[4,5],"traits":["zap"]},
	{"code":"Chi-7","name":"Plague Tamers","tier":1,"text":"Erreger, die sich wehren.","sets":["h_gas","b_mantel"],"tint":"#3a8a2a","guns":[&"pump_shotgun"],"life":160,"speed":3.8,"count":[4,5],"traits":["gas","maske","sanitaeter"]},
	{"code":"Chi-9","name":"Page Turners","tier":1,"text":"Bücher, die man nicht lesen darf.","sets":["m_splitter","b_anzug"],"tint":"#b89a18","guns":[&"pistol",&"quiet_smg"],"life":110,"speed":4.1,"count":[4,5],"traits":["feuer"]},
	{"code":"Psi-7","name":"Home Improvement","tier":0,"text":"Reißt verfluchte Häuser ab.","sets":["m_beton","b_weste"],"tint":"#d8801e","guns":[&"auto_shotgun",&"sawed_shotgun"],"life":170,"speed":3.8,"count":[4,5],"traits":["granate"]},
	{"code":"Psi-8","name":"The Silencers","tier":1,"text":"Sorgt dafür, dass Tote tot bleiben.","sets":["h_schaedel","b_leder"],"tint":"#c05a18","guns":[&"silent_rifle",&"quiet_smg"],"life":140,"speed":4.2,"count":[4,5],"traits":["still","elite"]},
	{"code":"Psi-9","name":"Abyss Gazers","tier":2,"text":"Schweres Gerät und zu viel gesehen.","sets":["h_binden","b_swat"],"tint":"#b01a1a","guns":[&"light_mg",&"anti_rifle"],"life":220,"speed":3.5,"count":[5,7],"traits":["schwer","psi"]},
	{"code":"Omega-0","name":"Ará Orún","tier":3,"text":"Tote Kollegen, die weiter Dienst haben.","sets":["h_schaedel","b_kutte"],"tint":"#c01a6a","guns":[&"silent_rifle"],"life":160,"speed":4.4,"count":[4,5],"traits":["spuk","unsterblich"]},
	{"code":"Omega-1","name":"Law's Left Hand","tier":2,"text":"Die Ethikkommission schickt Henker.","sets":["h_silber","b_anzug"],"tint":"#8a2aa0","guns":[&"heavy_pistol",&"marksman_rifle"],"life":170,"speed":4.2,"count":[3,4],"traits":["elite","still"]},
	{"code":"Omega-7","name":"Pandora's Box","tier":3,"text":"Aufgelöst, weil es schiefging. Offenbar nicht ganz.","sets":["h_kiefer","b_tank"],"tint":"#4a1a90","guns":[&"katana",&"minigun"],"life":320,"speed":4.6,"count":[3,3],"traits":["unsterblich","psi"]},
	{"code":"Omega-20","name":"Thought Police","tier":2,"text":"Weiß, was du gleich tust.","sets":["m_contessa","b_smoking"],"tint":"#4a20a8","guns":[&"pdw"],"life":140,"speed":4.3,"count":[4,5],"traits":["psi"]},
	{"code":"Stigma-9","name":"E.F.N.O.G.L.P.","tier":1,"text":"Fälscht heilige Zahnräder.","sets":["m_schrott","b_leder"],"tint":"#2050d8","guns":[&"full_rifle"],"life":130,"speed":4.1,"count":[4,5],"traits":["zap"]},
	{"code":"Delta-3","name":"Solomon's Hand","tier":2,"text":"Testtrupp aus den Achtzigern, nie abgemeldet.","sets":["h_veteran","b_mantel"],"tint":"#1a2f90","guns":[&"full_rifle",&"lever_rifle"],"life":150,"speed":4.0,"count":[4,5],"traits":["psi","spuk"]},
	{"code":"Titan-1","name":"Off the Books","tier":3,"text":"Steht in keiner Akte. Arbeitet mit Angst.","sets":["h_haube","b_mantel"],"tint":"#2a1038","guns":[&"silent_rifle",&"vector_smg"],"life":220,"speed":4.7,"count":[3,4],"traits":["spuk","elite","still"]},
]
## Eindringlinge. mood: 0 schießen auf alles, 1 helfen D-Klasse, 2 lassen dich in Ruhe, solange du sie in Ruhe lässt
const GROUPS := [
	{"name":"Chaos Insurgency","tier":0,"aim":"befreien","text":"Überläufer der Stiftung. Holen die D-Klasse raus und erschießen alle anderen.","sets":["h_tuch","b_swat"],"tint":"#b01818","guns":[&"full_rifle",&"light_mg",&"pump_shotgun"],"life":150,"speed":4.3,"count":[5,8],"traits":["granate","blend"],"mood":1},
	{"name":"Global Occult Coalition","tier":0,"text":"Die Weltpolizei gegen alles Anomale. Zerstört statt einzusperren.","sets":["h_visier","b_swat"],"tint":"#2f78d8","guns":[&"battle_rifle",&"light_mg"],"life":210,"speed":3.8,"count":[5,7],"traits":["schwer","schild"],"mood":0},
	{"name":"Serpent's Hand","tier":1,"text":"Holt Anomalien raus, um sie freizulassen.","sets":["h_zopf","b_kutte"],"tint":"#28c860","guns":[&"crossbow",&"quiet_smg"],"life":130,"speed":4.7,"count":[4,6],"traits":["psi","still"],"mood":1},
	{"name":"Sarkic Cult","tier":1,"text":"Kult des Fleisches.","sets":["h_kiefer","b_tank"],"tint":"#d8a018","guns":[&"machete",&"cleaver"],"life":260,"speed":4.6,"count":[4,6],"traits":["nahkampf","unsterblich"],"mood":0},
	{"name":"Church of the Broken God","tier":1,"text":"Beten Maschinen an, ersetzen sich Stück für Stück.","sets":["h_eisen","b_kutte"],"tint":"#c81860","guns":[&"sledge",&"drum_shotgun"],"life":230,"speed":3.5,"count":[4,6],"traits":["schwer","zap"],"mood":0},
	{"name":"Marshall, Carter and Dark","tier":1,"text":"Händler für sehr reiche Leute. Kaufen lieber, schießen aber auch.","sets":["h_pate","b_smoking"],"tint":"#c86a18","guns":[&"compact_pistol",&"pdw"],"life":130,"speed":4.1,"count":[4,5],"traits":["elite"],"mood":2},
	{"name":"Are We Cool Yet?","tier":1,"text":"Künstler. Ihre Werke explodieren.","sets":["m_disko","b_samt"],"tint":"#404040","guns":[&"machine_pistol",&"vector_smg"],"life":120,"speed":4.6,"count":[4,6],"traits":["feuer"],"mood":0},
	{"name":"Anderson Robotics","tier":1,"text":"Verkauft Androiden. Schickt Androiden.","sets":["r_wache"],"tint":"#c8c028","guns":[&"machine_pistol"],"life":280,"speed":3.6,"count":[3,5],"traits":["robot"],"mood":0},
	{"name":"Herman Fuller's Circus","tier":2,"text":"Der Zirkus ist in der Stadt. Leider.","sets":["m_puppe","b_samt"],"tint":"#a01820","guns":[&"bat",&"sawed_shotgun"],"life":170,"speed":5.0,"count":[5,7],"traits":["nahkampf","spuk"],"mood":0},
	{"name":"GRU Division P","tier":1,"text":"Sowjetische Altlast mit alten Gewehren.","sets":["h_veteran","b_mantel"],"tint":"#6a28a8","guns":[&"full_rifle",&"light_mg"],"life":160,"speed":3.9,"count":[5,7],"traits":["granate"],"mood":0},
	{"name":"The Factory","tier":2,"text":"Baut alles, auch Leute.","sets":["m_schrott","b_weste"],"tint":"#d85018","guns":[&"sledge",&"pump_shotgun"],"life":260,"speed":3.3,"count":[4,6],"traits":["schwer","feuer"],"mood":0},
	{"name":"Prometheus Labs","tier":2,"text":"Pleite, aber ihre Prototypen laufen noch.","sets":["m_napalm","b_mantel"],"tint":"#28a028","guns":[&"burst_carbine"],"life":140,"speed":4.1,"count":[4,5],"traits":["zap","psi"],"mood":0},
	{"name":"Unusual Incidents Unit","tier":0,"text":"Das FBI fürs Seltsame. Unterfinanziert.","sets":["h_dame","b_anzug"],"tint":"#38a8e0","guns":[&"pistol",&"pump_shotgun"],"life":110,"speed":4.2,"count":[4,6],"traits":[],"mood":0},
	{"name":"Manna Charitable Foundation","tier":1,"text":"Hilfsorganisation. Bringt Verbandszeug mitten in die Hölle.","sets":["m_zahnarzt","b_daune"],"tint":"#e028e0","guns":[],"life":120,"speed":4.0,"count":[3,4],"traits":["sanitaeter"],"mood":1},
	{"name":"The Daevites","tier":2,"text":"Ein Reich, das es nie gab. Bis eben.","sets":["m_shogun","b_pelz"],"tint":"#2028c0","guns":[&"katana",&"crossbow"],"life":220,"speed":4.5,"count":[4,6],"traits":["nahkampf","psi"],"mood":0},
	{"name":"The Fifth Church","tier":2,"text":"Hört Sterne. Fünf davon.","sets":["h_binden","b_kutte"],"tint":"#a0e020","guns":[&"prod",&"quiet_smg"],"life":150,"speed":4.3,"count":[5,5],"traits":["psi","spuk"],"mood":0},
	{"name":"Horizon Initiative","tier":1,"text":"Glaube und Gewehr.","sets":["h_haube","b_kutte"],"tint":"#d88818","guns":[&"battle_rifle",&"auto_shotgun"],"life":170,"speed":4.1,"count":[4,6],"traits":["feuer"],"mood":0},
	{"name":"The Chicago Spirit","tier":1,"text":"Gangster von 1928. Haben nie aufgehört.","sets":["h_grinsen","b_anzug"],"tint":"#188a50","guns":[&"machine_pistol",&"double_shotgun"],"life":140,"speed":4.3,"count":[5,7],"traits":[],"mood":0},
	{"name":"Ambrose Restaurants","tier":2,"text":"Köche. Suchen Zutaten.","sets":["m_metzger","b_weste"],"tint":"#606468","guns":[&"cleaver",&"pan"],"life":200,"speed":4.2,"count":[3,4],"traits":["nahkampf"],"mood":0},
	{"name":"Dr. Wondertainment","tier":2,"text":"Spielzeug! Bitte nicht anfassen.","sets":["m_puppe","b_samt"],"tint":"#7040e0","guns":[&"flare_pistol"],"life":130,"speed":4.6,"count":[4,5],"traits":["spuk"],"mood":2},
	{"name":"Three Moons Initiative","tier":3,"text":"Soldaten aus dem Jenseits.","sets":["h_silber","b_swat"],"tint":"#8a8e94","guns":[&"minigun",&"silent_rifle"],"life":260,"speed":4.0,"count":[4,5],"traits":["elite","unsterblich","psi"],"mood":0},
]
## Der Rat: nur wenn der Ratsbunker gewürfelt wurde (plan.gd CHANCE)
const COUNCIL := [
	{"name":"O5-1","text":"Halb Mensch, halb Leitung.","sets":["h_eisen","b_smoking"],"tint":"#2f50d8","guns":[&"burst_carbine"],"life":700,"speed":4.0,"traits":["zap","elite"]},
	{"name":"O5-2","text":"Segnet dich. Danach tut es weh.","sets":["h_witwe","b_mantel"],"tint":"#8a60d8","guns":[&"silent_rifle"],"life":700,"speed":4.0,"traits":["psi"]},
	{"name":"O5-3","text":"Trägt mehr Gold, als du wiegst.","sets":["h_pate","b_pelz"],"tint":"#e050a0","guns":[&"deagle"],"life":700,"speed":4.0,"traits":["elite"]},
	{"name":"O5-4","text":"Lächelt, seit Jahrzehnten dasselbe Lächeln.","sets":["h_grinsen","b_anzug"],"tint":"#e04040","guns":[&"heavy_pistol"],"life":700,"speed":4.0,"traits":["spuk"]},
	{"name":"O5-5","text":"War lange eingesperrt. Die Ketten trägt er freiwillig.","sets":["h_binden","b_tank"],"tint":"#e0a040","guns":[&"sledge"],"life":700,"speed":4.0,"traits":["unsterblich"]},
	{"name":"O5-6","text":"Letzter Cowboy der Stiftung.","sets":["h_veteran","b_leder"],"tint":"#a0d840","guns":[&"single_revolver"],"life":700,"speed":4.0,"traits":["elite","flink"]},
	{"name":"O5-7","text":"Gebaut, nicht geboren.","sets":["h_stahl","b_dame"],"tint":"#40e0a0","guns":[&"vector_smg"],"life":700,"speed":4.0,"traits":["flink","zap"]},
	{"name":"O5-8","text":"Sieht aus wie der Hausmeister. Ist er nicht.","sets":["h_moni","b_weste"],"tint":"#50c8e8","guns":[&"pump_shotgun"],"life":700,"speed":4.0,"traits":["still"]},
	{"name":"O5-9","text":"Hat deine Akte schon gelesen.","sets":["h_dame","b_mantel"],"tint":"#1f4a98","guns":[&"quiet_smg"],"life":700,"speed":4.0,"traits":["psi","still"]},
	{"name":"O5-10","text":"Liest dir vor, wie du stirbst.","sets":["m_splitter","b_samt"],"tint":"#1f7a78","guns":[&"marksman_rifle"],"life":700,"speed":4.0,"traits":["psi"]},
	{"name":"O5-11","text":"Verkauft beide Seiten.","sets":["m_blattgold","b_mantel"],"tint":"#8a5a18","guns":[&"pdw"],"life":700,"speed":4.0,"traits":["blend"]},
	{"name":"O5-12","text":"Keiner erinnert sich an das Gesicht.","sets":["h_silber","b_smoking"],"tint":"#60187a","guns":[&"silent_rifle"],"life":700,"speed":4.0,"traits":["spuk","elite"]},
	{"name":"O5-13","text":"Den gibt es offiziell nicht.","sets":["h_haube","b_smoking"],"tint":"#808080","guns":[&"minigun"],"life":700,"speed":4.0,"traits":["spuk","unsterblich"]},
]
## Kreaturen: Werte und Verhalten (crew.gd). Der Körper kommt aus facility/models/<Nummer>.glb (beast.gd).
## Ohne Modelldatei kommt eine Kreatur nicht vor. size = [Radius, Höhe] zum Anstoßen; Türen sind 1,7 × 2,45 m.
const OBJECTS := [
	{"id":"096","name":"096 · Der Lange","class":"EUCLID","tier":0,"heavy":false,"life":900,"speed":10.4,"damage":45,"size":[0.36,2.3]},
	{"id":"173","name":"173 · Die Statue","class":"EUCLID","tier":0,"heavy":false,"life":1400,"speed":15.0,"damage":90,"size":[0.36,2.0]},
	{"id":"682","name":"682 · Das Reptil","class":"KETER","tier":1,"heavy":true,"life":1600,"speed":5.6,"damage":55,"size":[0.62,1.4]},
	{"id":"106","name":"106 · Der Teer-Opa","class":"KETER","tier":1,"heavy":true,"life":800,"speed":2.6,"damage":25,"size":[0.36,1.7]},
	{"id":"610","name":"610 · Der Fleischmensch","class":"KETER","tier":1,"heavy":false,"life":420,"speed":1.5,"damage":9999,"size":[0.40,1.8]},
	{"id":"035","name":"035 · Die Maske","class":"KETER","tier":0,"heavy":false,"life":260,"speed":0.0,"damage":9999,"size":[0.30,1.7]},
	{"id":"966","name":"966 · Der Unsichtbare","class":"EUCLID","tier":2,"heavy":false,"life":380,"speed":4.6,"damage":160,"size":[0.34,2.3]},
	{"id":"3812","name":"3812 · Der Fehler","class":"KETER","tier":3,"heavy":true,"life":1200,"speed":3.0,"damage":35,"size":[0.45,2.2]},
	{"id":"939","name":"939 · Das Rudel","class":"KETER","tier":1,"heavy":true,"life":340,"speed":8.6,"damage":38,"size":[0.42,1.3]},
	{"id":"049","name":"049 · Der Arzt","class":"EUCLID","tier":1,"heavy":false,"life":900,"speed":3.3,"damage":9999,"size":[0.34,2.0]},
	{"id":"2521","name":"2521 · Der Lauscher","class":"KETER","tier":3,"heavy":true,"life":99999,"speed":6.4,"damage":55,"size":[0.34,2.3],"guest":true},
	{"id":"087","name":"087 · Das Unten","class":"EUCLID","tier":3,"heavy":true,"life":99999,"speed":2.0,"damage":9999,"size":[0.5,1.4],"guest":true},
	{"id":"1471","name":"1471 · Der Begleiter","class":"EUCLID","tier":3,"heavy":false,"life":99999,"speed":0.0,"damage":65,"size":[0.3,2.3],"guest":true},
	{"id":"131","name":"131 · Die Äuglein","class":"SAFE","tier":3,"heavy":false,"life":60,"speed":6.6,"damage":0,"size":[0.14,0.36],"guest":true},
]


## Eine Zeile nach Seltenheit ziehen: erst die Stufe, dann gleich verteilt darin.
## Kreaturen für die Zellen, sofern eine Modelldatei da ist. guest: kommt auf eigenen Wegen (wonders.gd, crew.gd)
static func present() -> Array:
	return OBJECTS.filter(func(row): return not row.get("guest",false) and preload("res://facility/beast.gd").has_model(row.id))


static func draw(rng: RandomNumberGenerator, list: Array, skip: Array = []) -> int:
	var pool := range(list.size()).filter(func(i): return i not in skip)
	var tiers := {}
	for i in pool:
		tiers.get_or_add(int(list[i].tier),[]).append(i)
	var sum := 0.0
	for tier in tiers:
		sum += ODDS[tier]
	var dice := rng.randf()*sum
	for tier in tiers:
		dice -= ODDS[tier]
		if dice<=0.0:
			return tiers[tier][rng.randi_range(0,tiers[tier].size()-1)]
	return pool[-1] if not pool.is_empty() else -1
