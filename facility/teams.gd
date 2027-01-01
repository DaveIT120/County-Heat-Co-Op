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
	{"code":"Alpha-1","name":"Red Right Hand","tier":3,"text":"Die Spezialeinheit des O5-Rats. Kümmert sich um das, was niemand wissen darf.","tint":"#0124cb","guns":[&"burst_carbine",&"silent_rifle"],"life":260,"speed":4.4,"count":[3,4],"traits":["elite","blend"]},
	{"code":"Alpha-4","name":"Pony Express","tier":0,"text":"Arbeitet getarnt bei Post und Paketdiensten und fängt dort verdächtige Sendungen ab.","tint":"#4b11c8","guns":[&"pdw",&"compact_pistol"],"life":120,"speed":4.6,"count":[4,5],"traits":["still"]},
	{"code":"Alpha-9","aim":"jagen","name":"Last Hope","tier":2,"text":"Bildet menschliche Anomalien aus und nimmt sie mit in den Einsatz.","tint":"#6b21b0","guns":[&"light_carbine"],"life":170,"speed":4.2,"count":[3,4],"traits":["psi","unsterblich"]},
	{"code":"Beta-1","name":"Cauterizers","tier":1,"text":"Sucht Spitzel und undichte Stellen in den eigenen Reihen. Sehr geheim.","tint":"#8c1eac","guns":[&"heavy_pistol",&"quiet_smg"],"life":140,"speed":4.2,"count":[4,5],"traits":["still"]},
	{"code":"Beta-2","name":"Bayou Boys","tier":0,"text":"Sumpfeinheit aus Louisiana, zu Hause in jedem Morast.","tint":"#cb007e","guns":[&"pump_shotgun",&"lever_rifle"],"life":140,"speed":3.9,"count":[4,6],"traits":[]},
	{"code":"Beta-4","aim":"jagen","name":"Castaways","tier":0,"text":"Hilft Tierschützern, wenn die Tiere nicht normal sind.","tint":"#fe2829","guns":[&"bolt_rifle",&"pump_shotgun"],"life":130,"speed":4.1,"count":[4,5],"traits":["zap"]},
	{"code":"Beta-7","name":"Maz Hatters","tier":0,"text":"Gift, Seuchen, Strahlung. Plant auch für den Fall, dass es die ganze Welt trifft.","tint":"#cc0105","guns":[&"police_smg",&"light_carbine"],"life":150,"speed":3.8,"count":[4,6],"traits":["gas","maske"]},
	{"code":"Beta-777","name":"Hecate's Spear","tier":2,"text":"Untersucht Rituale und entwickelt Gegenzauber, wenn nötig im Nahkampf.","tint":"#ca4e02","guns":[&"marksman_rifle"],"life":150,"speed":4.0,"count":[3,4],"traits":["psi"]},
	{"code":"Gamma-4","name":"Blondebeard's Crew","tier":2,"text":"Fünf Leute für Mond, Vakuum und Schwerelosigkeit.","tint":"#cd7c04","guns":[&"bullpup_rifle"],"life":190,"speed":3.4,"count":[5,5],"traits":["maske"]},
	{"code":"Gamma-4","name":"Green Stags","tier":0,"text":"Arbeitet in Wald und Wildnis für die Abteilung Kryptozoologie.","tint":"#caa201","guns":[&"bolt_rifle",&"crossbow"],"life":130,"speed":4.4,"count":[4,5],"traits":["weit","still"]},
	{"code":"Gamma-5","name":"Red Herrings","tier":0,"text":"Löscht und fälscht Erinnerungen, damit sich nichts herumspricht.","tint":"#72cb02","guns":[&"quiet_smg",&"pistol"],"life":110,"speed":4.2,"count":[4,5],"traits":["gas","still"]},
	{"code":"Gamma-6","name":"Deep Feeders","tier":1,"text":"Untersucht, was ganz unten im Meer lebt.","tint":"#4fa427","guns":[&"crossbow",&"auto_shotgun"],"life":200,"speed":3.3,"count":[3,5],"traits":["maske"]},
	{"code":"Gamma-13","name":"Asimov's Lawbringers","tier":1,"text":"Jagt Androiden und stürmt die Büros von Anderson Robotics.","tint":"#02bd64","guns":[&"burst_carbine"],"life":150,"speed":4.2,"count":[4,5],"traits":["zap"]},
	{"code":"Delta-4","name":"Minutemen","tier":0,"text":"Zuerst am Ort, sperrt alles ab und verstärkt die anderen.","tint":"#0eba81","guns":[&"light_carbine",&"full_rifle"],"life":110,"speed":4.5,"count":[6,8],"traits":[]},
	{"code":"Delta-5","name":"Front Runners","tier":1,"text":"Tief getarnte Zellen, die eine Anomalie holen, bevor andere Gruppen sie kriegen.","tint":"#1eadb1","guns":[&"vector_smg",&"pdw"],"life":120,"speed":5.2,"count":[4,5],"traits":["flink"]},
	{"code":"Delta-14","name":"Winter Wonderland","tier":1,"text":"Einsätze bei Schnee, Eis und allem, was Kälte macht.","tint":"#0598b3","guns":[&"battle_rifle"],"life":160,"speed":3.9,"count":[4,5],"traits":["kaelte"]},
	{"code":"Delta-45","name":"Rolling Thunder","tier":1,"text":"Luftunterstützung für die anderen Einheiten.","tint":"#0282ce","guns":[&"light_mg",&"burst_carbine"],"life":150,"speed":3.9,"count":[4,5],"traits":["granate"]},
	{"code":"Epsilon-6","name":"Village Idiots","tier":0,"text":"Räumt auf dem Land und in Vorstädten auf.","tint":"#024cb0","guns":[&"double_shotgun",&"lever_rifle"],"life":130,"speed":4.0,"count":[5,7],"traits":[]},
	{"code":"Epsilon-7","name":"Forget Me Nots","tier":1,"text":"Stört heimlich die Forschung an Mitteln, die Erinnerungen zurückholen.","tint":"#98acfd","guns":[&"quiet_smg"],"life":120,"speed":4.1,"count":[4,5],"traits":["gas","still"]},
	{"code":"Epsilon-9","aim":"jagen","name":"Fire Eaters","tier":1,"text":"Kämpft mit Feuer und arbeitet dort, wo es andere nicht aushalten.","tint":"#baa1f8","guns":[&"pump_shotgun",&"auto_shotgun"],"life":190,"speed":3.7,"count":[3,5],"traits":["feuer","maske"]},
	{"code":"Epsilon-11","aim":"jagen","name":"Nine-Tailed Fox","tier":0,"text":"Die Einheit für Ausbrüche in den eigenen Anlagen. Wenn nichts mehr hilft, kommen sie.","tint":"#cdaff6","guns":[&"bullpup_smg",&"light_carbine"],"life":160,"speed":4.4,"count":[6,9],"traits":["blend","sanitaeter"]},
	{"code":"Epsilon-13","name":"Manifest Destiny","tier":1,"text":"Erkundet riesige Gegenden, für die es keine Karte gibt.","tint":"#e3acf3","guns":[&"full_rifle"],"life":140,"speed":4.4,"count":[4,5],"traits":["licht"]},
	{"code":"Zeta-9","name":"Mole Rats","tier":0,"text":"Unterirdisches und Enges, vor allem wenn der Raum sich nicht an die Regeln hält.","tint":"#fd9dde","guns":[&"sawed_shotgun",&"machine_pistol"],"life":150,"speed":4.3,"count":[4,6],"traits":["licht"]},
	{"code":"Eta-4","name":"Begone Thoth","tier":2,"text":"Kluge Seevögel, die Informationen sammeln und zur Not in der Luft kämpfen.","tint":"#fbafb3","guns":[&"pdw"],"life":80,"speed":5.6,"count":[5,7],"traits":["flink"]},
	{"code":"Eta-5","aim":"jagen","name":"Jäeger Bombers","tier":2,"text":"Fängt Gegner, die größer als dreißig Meter sind.","tint":"#fd989c","guns":[&"anti_rifle",&"light_mg"],"life":220,"speed":3.3,"count":[3,4],"traits":["schwer","granate"]},
	{"code":"Eta-10","aim":"jagen","name":"See No Evil","tier":1,"text":"Sichert Dinge, die man nicht ansehen darf. Darum sehen sie nur über Kamera.","tint":"#fdc29e","guns":[&"light_carbine"],"life":150,"speed":4.1,"count":[4,5],"traits":["maske","blend"]},
	{"code":"Eta-11","name":"Savage Beasts","tier":1,"text":"Zuständig für Klänge und Musik, die gefährlich sind.","tint":"#fcd39b","guns":[&"drum_shotgun",&"machine_pistol"],"life":150,"speed":4.6,"count":[4,5],"traits":["psi"]},
	{"code":"Eta-77","name":"Spheres Within Spheres","tier":2,"text":"Fünfzehn Leute der Taktischen Theologie, gegen angriffslustige Religionen.","tint":"#fdfab4","guns":[&"battle_rifle"],"life":170,"speed":4.0,"count":[5,6],"traits":["psi"]},
	{"code":"Theta-4","aim":"jagen","name":"Gardeners","tier":0,"text":"Pflanzen, die sich ausbreiten und zurückbeißen.","tint":"#d4fd9a","guns":[&"pump_shotgun"],"life":140,"speed":3.9,"count":[4,5],"traits":["feuer","maske"]},
	{"code":"Theta-5","name":"The Bigger Boat","tier":1,"text":"Alles, was Schiffe angreift oder selbst eins ist.","tint":"#bdebaa","guns":[&"light_mg",&"crossbow"],"life":170,"speed":3.8,"count":[4,5],"traits":["schwer"]},
	{"code":"Theta-90","name":"Angle Grinders","tier":2,"text":"Arbeitet in Räumen, deren Winkel nicht stimmen.","tint":"#97fdd0","guns":[&"burst_carbine"],"life":150,"speed":4.2,"count":[4,5],"traits":["spuk"]},
	{"code":"Iota-10","name":"Damn Feds","tier":0,"text":"Getarnt in echten Behörden. Lässt Beweise zur Stiftung verschwinden.","tint":"#a4ede9","guns":[&"pistol",&"police_smg"],"life":110,"speed":4.2,"count":[4,6],"traits":[]},
	{"code":"Kappa-10","name":"Skynet","tier":2,"text":"Künstliche Agenten gegen Anomalien im Netz.","tint":"#2082fc","guns":[&"machine_pistol"],"life":300,"speed":3.4,"count":[3,4],"traits":["robot"]},
	{"code":"Lambda-5","aim":"jagen","name":"White Rabbits","tier":2,"text":"Reist durch Wirklichkeiten, die keinen Sinn ergeben.","tint":"#3bb6fd","guns":[&"vector_smg"],"life":150,"speed":5.0,"count":[4,5],"traits":["spuk","flink"]},
	{"code":"Lambda-14","name":"One Star Reviewers","tier":1,"text":"Prüft verfluchte Läden und Restaurants. Ein Stern.","tint":"#0cc1e0","guns":[&"compact_pistol",&"pdw"],"life":110,"speed":4.3,"count":[4,5],"traits":[]},
	{"code":"Mu-0","aim":"jagen","name":"Maxwell's Demons","tier":2,"text":"Sperrt Dämonen ein und kennt sich bedenklich gut damit aus.","tint":"#3edce2","guns":[&"sawed_shotgun"],"life":180,"speed":4.1,"count":[3,5],"traits":["feuer","psi"]},
	{"code":"Mu-13","aim":"jagen","name":"Ghostbusters","tier":1,"text":"Spürt auf, was durch Wände geht und trotzdem denkt.","tint":"#2decaf","guns":[&"prod",&"light_carbine"],"life":150,"speed":4.0,"count":[4,4],"traits":["zap"]},
	{"code":"Nu-7","aim":"jagen","name":"Hammer Down","tier":1,"text":"Ein ganzes Bataillon für den Fall, dass eine Anlage komplett verloren ist.","tint":"#1ffe94","guns":[&"light_mg",&"full_rifle"],"life":230,"speed":3.5,"count":[6,9],"traits":["schwer","granate","schild"]},
	{"code":"Xi-8","aim":"jagen","name":"Last to Fall","tier":2,"text":"Jagt auf sechs Kontinenten alles, was der Fleischkult hinterlassen hat.","tint":"#7eda58","guns":[&"light_mg",&"auto_shotgun"],"life":240,"speed":3.7,"count":[5,7],"traits":["feuer","schwer"]},
	{"code":"Omicron Rho","name":"The Dream Team","tier":3,"text":"Steigt in fremde Träume ein und holt heraus, was dort nicht hingehört.","tint":"#a0fd1e","guns":[&"quiet_smg"],"life":140,"speed":4.4,"count":[3,4],"traits":["psi","spuk"]},
	{"code":"Pi-1","name":"City Slickers","tier":0,"text":"Großstadt-Anomalien, vor allem rund um New York.","tint":"#fdd11d","guns":[&"police_smg",&"pump_shotgun"],"life":120,"speed":4.5,"count":[4,6],"traits":["flink"]},
	{"code":"Rho-1","name":"The Professors","tier":1,"text":"Zuständig für Universitäten, an denen Unmögliches gelehrt wird.","tint":"#fda520","guns":[&"double_shotgun",&"pistol"],"life":110,"speed":3.9,"count":[4,5],"traits":[]},
	{"code":"Rho-9","name":"Technical Support","tier":0,"text":"Hält die Rechner der Stiftung am Laufen. Auch jetzt noch.","tint":"#fd7420","guns":[&"pdw",&"compact_pistol"],"life":110,"speed":4.1,"count":[4,5],"traits":["zap","licht"]},
	{"code":"Sigma-3","name":"Bibliographers","tier":1,"text":"Schleicht sich in die Szene ein, am liebsten in eine gewisse Bibliothek.","tint":"#fd3335","guns":[&"quiet_smg"],"life":120,"speed":4.2,"count":[3,5],"traits":["still"]},
	{"code":"Sigma-9","name":"Valkyries","tier":1,"text":"Kleine Luftlandeeinheit gegen alles, was fliegt.","tint":"#fe20ab","guns":[&"burst_carbine",&"marksman_rifle"],"life":150,"speed":4.9,"count":[4,5],"traits":["flink","sanitaeter"]},
	{"code":"Sigma-66","name":"Sixteen Tons","tier":1,"text":"Gefangene anderer Gruppen, deren Können die Stiftung nutzt.","tint":"#bb40dd","guns":[&"full_rifle",&"sawed_shotgun"],"life":170,"speed":4.2,"count":[5,7],"traits":[]},
	{"code":"Tau-5","aim":"jagen","name":"Samsara","tier":3,"text":"Cyborgs in geklonten Körpern aus dem Fleisch eines toten Gottes. Sterben, aufwachen, weitermachen.","tint":"#9540dd","guns":[&"minigun",&"burst_carbine"],"life":280,"speed":3.9,"count":[4,4],"traits":["unsterblich","psi"]},
	{"code":"Rēsh-1","name":"Seat of Consciousness","tier":3,"text":"Untersteht nur dem Administrator und behält den O5-Rat im Auge.","tint":"#5a15e8","guns":[&"silent_rifle"],"life":240,"speed":4.3,"count":[3,4],"traits":["elite","psi","still"]},
	{"code":"Upsilon-4","name":"Sugar Pill","tier":0,"text":"Dämmt Seuchen ein, auch solche, die nur aus Gedanken bestehen.","tint":"#2149fd","guns":[&"police_smg"],"life":120,"speed":4.0,"count":[4,5],"traits":["sanitaeter","gas"]},
	{"code":"Upsilon-11","name":"Avalon's Wake","tier":2,"text":"Verteidigt Anlagen und kämpft vor allem gegen die Chaos Insurgency.","tint":"#0582cd","guns":[&"battle_rifle",&"light_mg"],"life":210,"speed":3.8,"count":[4,6],"traits":["schild"]},
	{"code":"Upsilon-23","name":"Art Critics","tier":1,"text":"Sichert Kunst, die tötet. Meistens von Are We Cool Yet?.","tint":"#0297b1","guns":[&"compact_pistol",&"vector_smg"],"life":120,"speed":4.3,"count":[4,5],"traits":[]},
	{"code":"Phi-2","aim":"jagen","name":"Clever Girls","tier":1,"text":"Erforscht, verfolgt und fängt Urzeitliches, vor allem Dinosaurier.","tint":"#0ebb84","guns":[&"marksman_rifle",&"auto_shotgun"],"life":140,"speed":4.7,"count":[4,5],"traits":["zap"]},
	{"code":"Chi-7","name":"Plague Tamers","tier":1,"text":"Erreger, Gifte und Mikroben, die sich wehren.","tint":"#4da427","guns":[&"pump_shotgun"],"life":160,"speed":3.8,"count":[4,5],"traits":["gas","maske","sanitaeter"]},
	{"code":"Chi-9","name":"Page Turners","tier":1,"text":"Findet Bücher, die man nicht lesen darf, und sorgt dafür, dass es keiner tut.","tint":"#cba201","guns":[&"pistol",&"quiet_smg"],"life":110,"speed":4.1,"count":[4,5],"traits":["feuer"]},
	{"code":"Psi-7","name":"Home Improvement","tier":0,"text":"Untersucht verfluchte Häuser. Wenn das nicht hilft, reißt sie sie ab.","tint":"#cc7a01","guns":[&"auto_shotgun",&"sawed_shotgun"],"life":170,"speed":3.8,"count":[4,5],"traits":["granate"]},
	{"code":"Psi-8","aim":"jagen","name":"The Silencers","tier":1,"text":"Kappt jede Leitung zu Begrabenen und sorgt dafür, dass Tote tot bleiben.","tint":"#ca5004","guns":[&"silent_rifle",&"quiet_smg"],"life":140,"speed":4.2,"count":[4,5],"traits":["still","elite"]},
	{"code":"Psi-9","aim":"jagen","name":"Abyss Gazers","tier":2,"text":"Schweres Gerät und geweitete Sinne. Hat zu lange hineingesehen.","tint":"#cc0205","guns":[&"light_mg",&"anti_rifle"],"life":220,"speed":3.5,"count":[5,7],"traits":["schwer","psi"]},
	{"code":"Omega-0","aim":"jagen","name":"Ará Orún","tier":3,"text":"Erinnerungen toter Kollegen, die aus den Rechnern heraus die Lebenden beschützen.","tint":"#cc027e","guns":[&"silent_rifle"],"life":160,"speed":4.4,"count":[4,5],"traits":["spuk","unsterblich"]},
	{"code":"Omega-1","name":"Law's Left Hand","tier":2,"text":"Die Hand der Ethikkommission. Beseitigt Vorgesetzte, die zu weit gehen.","tint":"#8d1dad","guns":[&"heavy_pistol",&"marksman_rifle"],"life":170,"speed":4.2,"count":[3,4],"traits":["elite","still"]},
	{"code":"Omega-7","aim":"jagen","name":"Pandora's Box","tier":3,"text":"Ein Versuch mit Anomalien als Soldaten. Aufgelöst, weil er schiefging.","tint":"#6b21b0","guns":[&"katana",&"minigun"],"life":320,"speed":4.6,"count":[3,3],"traits":["unsterblich","psi"]},
	{"code":"Omega-20","name":"Thought Police","tier":2,"text":"Teils Hellseher, teils Schützen. Holt Leute ab, bevor sie etwas tun.","tint":"#4a10ba","guns":[&"pdw"],"life":140,"speed":4.3,"count":[4,5],"traits":["psi"]},
	{"code":"Stigma-9","name":"E.F.N.O.G.L.P.","tier":1,"text":"Fälscht heilige Zahnräder, um die Kirche des zerbrochenen Gottes zu blamieren.","tint":"#0024cb","guns":[&"full_rifle"],"life":130,"speed":4.1,"count":[4,5],"traits":["zap"]},
	{"code":"Delta-3","name":"Solomon's Hand","tier":2,"text":"Testtrupp von 1985, stationiert unter einem See, 1990 aufgelöst. Keiner hat es ihnen gesagt.","tint":"#00157b","guns":[&"full_rifle",&"lever_rifle"],"life":150,"speed":4.0,"count":[4,5],"traits":["psi","spuk"]},
	{"code":"Titan-1","name":"Off the Books","tier":3,"text":"Steht in keiner Akte. Schützt wichtige Leute und arbeitet mit Angst.","tint":"#3f1267","guns":[&"silent_rifle",&"vector_smg"],"life":220,"speed":4.7,"count":[3,4],"traits":["spuk","elite","still"]},
]
## aim (aims.gd), nach dem, was das Wiki über die Gruppen erzählt: jagen Kreaturen vernichten · freilassen Zellen öffnen, mit den
## Kreaturen herrscht Waffenruhe · sammeln Beute einsacken und verschwinden · maschine zuerst zu Uhrwerk und Rechner, dann sammeln ·
## opfern Leute töten · befreien D-Klasse hinausbringen (retter: auch Forscher) · helfen Geschenke verteilen. Bei Einheiten heißt
## jagen: zu den Kreaturen statt zu den Forschern.
## Eindringlinge. mood: 0 schießen auf alles, 1 helfen D-Klasse, 2 lassen dich in Ruhe, solange du sie in Ruhe lässt
const GROUPS := [
	{"name":"Chaos Insurgency","tier":0,"aim":"befreien","text":"Abtrünnige der Stiftung. Holen die D-Klasse raus und bekämpfen ihre alten Kollegen.","tint":"#f80203","guns":[&"full_rifle",&"light_mg",&"pump_shotgun"],"life":150,"speed":4.3,"count":[5,8],"traits":["granate","blend"],"mood":1},
	{"name":"Global Occult Coalition","aim":"jagen","tier":0,"text":"Die Weltpolizei gegen Anomalien. Zerstört sie, bevor die Stiftung sie einsperren kann.","tint":"#046ff7","guns":[&"battle_rifle",&"light_mg"],"life":210,"speed":3.8,"count":[5,7],"traits":["schwer","schild"],"mood":0},
	{"name":"Serpent's Hand","aim":"freilassen","tier":1,"text":"Hält Anomalien für Mitbewohner der Welt und lässt sie frei.","tint":"#0bfa69","guns":[&"crossbow",&"quiet_smg"],"life":130,"speed":4.7,"count":[4,6],"traits":["psi","still"],"mood":1},
	{"name":"Sarkic Cult","aim":"opfern","pakt":true,"tier":1,"text":"Betet Götter aus Fleisch an und formt den eigenen Körper um. Opfer gehören dazu.","tint":"#fbcc05","guns":[&"machete",&"cleaver"],"life":260,"speed":4.6,"count":[4,6],"traits":["nahkampf","unsterblich"],"mood":0},
	{"name":"Church of the Broken God","aim":"maschine","tier":1,"text":"Ihr Gott ist eine zerbrochene Maschine. Sie sammeln die Teile und ersetzen an sich selbst Fleisch durch Messing.","tint":"#fa046e","guns":[&"sledge",&"drum_shotgun"],"life":230,"speed":3.5,"count":[4,6],"traits":["schwer","zap"],"mood":0},
	{"name":"Marshall, Carter and Dark","aim":"sammeln","tier":1,"text":"Händler für sehr Reiche. Kaufen, bestechen, erpressen. Selbst schießen ist ihnen zu gewöhnlich.","tint":"#fd7e07","guns":[&"compact_pistol",&"pdw"],"life":130,"speed":4.1,"count":[4,5],"traits":["elite"],"mood":2},
	{"name":"Are We Cool Yet?","aim":"freilassen","tier":1,"text":"Künstler, deren Werke manchmal das Publikum umbringen. Genau das ist der Punkt.","tint":"#535353","guns":[&"machine_pistol",&"vector_smg"],"life":120,"speed":4.6,"count":[4,6],"traits":["feuer"],"mood":0},
	{"name":"Anderson Robotics","aim":"maschine","tier":1,"text":"Baut und verkauft Androiden. Schickt Androiden, wenn es Ärger gibt.","tint":"#fbfb22","guns":[&"machine_pistol"],"life":280,"speed":3.6,"count":[3,5],"traits":["robot"],"mood":0},
	{"name":"Herman Fuller's Circus","aim":"opfern","tier":2,"text":"Der Zirkus sucht neue Attraktionen. Freiwillig geht kaum einer mit.","tint":"#e30c20","guns":[&"bat",&"sawed_shotgun"],"life":170,"speed":5.0,"count":[5,7],"traits":["nahkampf","spuk"],"mood":0},
	{"name":"GRU Division P","aim":"sammeln","tier":1,"text":"Sowjetischer Geheimdienst fürs Übersinnliche. Wenig Geld, alte Gewehre, viel Erfahrung.","tint":"#ac02f3","guns":[&"full_rifle",&"light_mg"],"life":160,"speed":3.9,"count":[5,7],"traits":["granate"],"mood":0},
	{"name":"The Factory","aim":"opfern","tier":2,"text":"Fließband für Anomalien. Die Arbeiter sind selten freiwillig dort.","tint":"#fb4d1d","guns":[&"sledge",&"pump_shotgun"],"life":260,"speed":3.3,"count":[4,6],"traits":["schwer","feuer"],"mood":0},
	{"name":"Prometheus Labs","aim":"sammeln","tier":2,"text":"Baute Technik aus Anomalien und verkaufte sie. Pleite, aber die Prototypen laufen.","tint":"#0dca07","guns":[&"burst_carbine"],"life":140,"speed":4.1,"count":[4,5],"traits":["zap","psi"],"mood":0},
	{"name":"Unusual Incidents Unit","aim":"befreien","retter":true,"tier":0,"text":"Das FBI fürs Seltsame. Meint es gut, hat aber kein Geld.","tint":"#07bbfb","guns":[&"pistol",&"pump_shotgun"],"life":110,"speed":4.2,"count":[4,6],"traits":[],"mood":1},
	{"name":"Manna Charitable Foundation","aim":"helfen","gifts":[&"first_aid",&"bandage",&"stim_health"],"tier":1,"text":"Hilft Armen und Katastrophenopfern, auch mit Anomalien. Schießt nicht.","tint":"#f902f4","guns":[],"life":120,"speed":4.0,"count":[3,4],"traits":["sanitaeter"],"mood":1},
	{"name":"The Daevites","aim":"opfern","tier":2,"text":"Ein uraltes Reich, das sich rückwirkend in die Geschichte schreibt. Lebt von Opfern.","tint":"#0628fa","guns":[&"katana",&"crossbow"],"life":220,"speed":4.5,"count":[4,6],"traits":["nahkampf","psi"],"mood":0},
	{"name":"The Fifth Church","aim":"freilassen","tier":2,"text":"Hört auf fünf Sterne. Keiner weiß, was sie antworten.","tint":"#9bfc04","guns":[&"prod",&"quiet_smg"],"life":150,"speed":4.3,"count":[5,5],"traits":["psi","spuk"],"mood":0},
	{"name":"Horizon Initiative","aim":"jagen","tier":1,"text":"Mehrere Religionen gemeinsam gegen das Unheilige. Holen es oder vernichten es.","tint":"#fd9905","guns":[&"battle_rifle",&"auto_shotgun"],"life":170,"speed":4.1,"count":[4,6],"traits":["feuer"],"mood":0},
	{"name":"The Chicago Spirit","aim":"sammeln","tier":1,"text":"Gangster aus der Zeit der Prohibition, die mit Anomalien reich wurden. Offiziell aufgelöst.","tint":"#04b257","guns":[&"machine_pistol",&"double_shotgun"],"life":140,"speed":4.3,"count":[5,7],"traits":[],"mood":0},
	{"name":"Ambrose Restaurants","aim":"opfern","tier":2,"text":"Feine Küche für Gäste aller Welten. Die Zutaten holen sie selbst.","tint":"#656565","guns":[&"cleaver",&"pan"],"life":200,"speed":4.2,"count":[3,4],"traits":["nahkampf"],"mood":0},
	{"name":"Dr. Wondertainment","aim":"helfen","gifts":[&"flummi",&"stim_speed",&"smoke_grenade",&"flashbang"],"tier":2,"text":"Spielzeug mit Nebenwirkungen. Meint es nie böse.","tint":"#9539f9","guns":[&"flare_pistol"],"life":130,"speed":4.6,"count":[4,5],"traits":["spuk"],"mood":2},
	{"name":"Three Moons Initiative","aim":"jagen","tier":3,"text":"Soldaten aus einer anderen Welt, die uns beschützen, ob wir wollen oder nicht.","tint":"#525252","guns":[&"minigun",&"silent_rifle"],"life":260,"speed":4.0,"count":[4,5],"traits":["elite","unsterblich","psi"],"mood":0},
]
## Der Rat: in drei von hundert Durchgängen (rat), dann gibt es auch den Ratsbunker (plan.gd)
const COUNCIL := [
	{"name":"O5-1","text":"Der Gründer. Eigentlich längst tot, nur Maschinen und Wille halten ihn aufrecht. Die anderen haben Angst vor ihm.","tint":"#5270fe","guns":[&"burst_carbine"],"life":700,"speed":4.0,"traits":["zap","elite"]},
	{"name":"O5-2","text":"Die Nazarenerin. Trägt immer Handschuhe, damit keiner die Narben sieht. Biegt die Wirklichkeit.","tint":"#b074e6","guns":[&"silent_rifle"],"life":700,"speed":4.0,"traits":["psi"]},
	{"name":"O5-3","text":"Das allsehende Auge. Redet fast nur über Bildschirme, sagt Dinge voraus und ist vielleicht gar kein Mensch.","tint":"#fd65c4","guns":[&"deagle"],"life":700,"speed":4.0,"traits":["elite"]},
	{"name":"O5-4","text":"Der Botschafter. Verhandelt draußen und ist zu Fuß unmöglich schnell.","tint":"#fe5656","guns":[&"heavy_pistol"],"life":700,"speed":4.0,"traits":["spuk"]},
	{"name":"O5-5","text":"Blackbird. Fröhlich, viel zu freundlich und genau deshalb gefährlich.","tint":"#febc58","guns":[&"sledge"],"life":700,"speed":4.0,"traits":["unsterblich"]},
	{"name":"O5-6","text":"Der Amerikaner. Weißer Hut, große Klappe und sehr gut mit der Peitsche.","tint":"#c1fe71","guns":[&"single_revolver"],"life":700,"speed":4.0,"traits":["elite","flink"]},
	{"name":"O5-7","text":"„Zähne“. Sieht aus wie ein Mensch, bis es das nicht mehr tut.","tint":"#5bfeaf","guns":[&"vector_smg"],"life":700,"speed":4.0,"traits":["flink","zap"]},
	{"name":"O5-8","text":"Der Neue. Vorsichtig, schreckhaft und dabei, sich selbst umzubauen.","tint":"#5ae6fe","guns":[&"pump_shotgun"],"life":700,"speed":4.0,"traits":["still"]},
	{"name":"O5-9","text":"Die Außenseiterin. Geologin, 53, Gehstock mit Jade. Will Anomalien verstehen statt wegsperren.","tint":"#01367c","guns":[&"quiet_smg"],"life":700,"speed":4.0,"traits":["psi","still"]},
	{"name":"O5-10","text":"Die Archivarin. Kennt jede Akte, auch die aus Zeitlinien, die es nicht mehr gibt.","tint":"#10676a","guns":[&"marksman_rifle"],"life":700,"speed":4.0,"traits":["psi"]},
	{"name":"O5-11","text":"Der Vater der Lügen. Leitet die Desinformation und trägt nur das Teuerste.","tint":"#7a4a01","guns":[&"pdw"],"life":700,"speed":4.0,"traits":["blend"]},
	{"name":"O5-12","text":"Der Buchhalter. Massig, teurer Anzug, viel Schmuck, Brille auch bei Nacht. Seine Zahlen stimmen immer.","tint":"#551268","guns":[&"silent_rifle"],"life":700,"speed":4.0,"traits":["spuk","elite"]},
	{"name":"O5-13","text":"Das Zünglein an der Waage. Gibt es offiziell nicht, seine Stimme wird herumgereicht.","tint":"#929292","guns":[&"minigun"],"life":700,"speed":4.0,"traits":["spuk","unsterblich"]},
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
	{"id":"457","name":"457 · Der Brennende","class":"EUCLID","tier":0,"heavy":false,"life":700,"speed":3.6,"damage":32,"size":[0.34,1.9]},
	{"id":"009","name":"009 · Das rote Eis","class":"EUCLID","tier":0,"heavy":false,"life":900,"speed":0.0,"damage":0,"size":[0.42,1.8]},
	{"id":"217","name":"217 · Die Aufgezogenen","class":"KETER","tier":1,"heavy":false,"life":380,"speed":3.6,"damage":26,"size":[0.34,1.8]},
	{"id":"066","name":"066 · Das Knäuel","class":"EUCLID","tier":0,"heavy":false,"life":420,"speed":3.9,"damage":22,"size":[0.36,0.9]},
	{"id":"250","name":"250 · Das Skelett","class":"EUCLID","tier":1,"heavy":true,"life":1300,"speed":5.4,"damage":58,"size":[0.60,1.9]},
	{"id":"822","name":"822 · Der Minenkaktus","class":"EUCLID","tier":0,"heavy":false,"life":650,"speed":0.0,"damage":0,"size":[0.60,1.4]},
	{"id":"008","name":"008 · Die Erwachten","class":"EUCLID","tier":0,"heavy":false,"life":240,"speed":5.0,"damage":20,"size":[0.34,1.75]},
	{"id":"1360","name":"1360 · Der Androide","class":"EUCLID","tier":1,"heavy":false,"life":800,"speed":5.2,"damage":38,"size":[0.34,1.95]},
	{"id":"3199","name":"3199 · Die Brut","class":"KETER","tier":1,"heavy":true,"life":420,"speed":6.2,"damage":30,"size":[0.38,2.1]},
	{"id":"990","name":"990 · Der Traummann","class":"KETER","tier":1,"heavy":false,"life":600,"speed":0.0,"damage":60,"size":[0.32,2.2]},
	{"id":"2521","name":"2521 · Der Lauscher","class":"KETER","tier":3,"heavy":true,"life":99999,"speed":6.4,"damage":55,"size":[0.34,2.3],"guest":true},
	{"id":"087","name":"087 · Das Unten","class":"EUCLID","tier":3,"heavy":true,"life":99999,"speed":2.0,"damage":9999,"size":[0.5,1.4],"guest":true},
	{"id":"1471","name":"1471 · Der Begleiter","class":"EUCLID","tier":3,"heavy":false,"life":99999,"speed":0.0,"damage":65,"size":[0.3,2.3],"guest":true},
	{"id":"131","name":"131 · Die Äuglein","class":"SAFE","tier":3,"heavy":false,"life":60,"speed":6.6,"damage":0,"size":[0.14,0.36],"guest":true},
]


## Es sind immer genau vier, und jede ist gleich wahrscheinlich. 079, 087, 2521 und 1471 sitzen in keiner Zelle.
const MANY := 4
const PLACED := ["079","087","2521","1471"]
## Kommen aus eigener Kraft nicht von der Stelle. Eine von den anderen muss dabei sein, sonst bricht keine aus.
const STILL := ["035","009","822","990"]
## Nur für Tests: diese statt der gewürfelten
static var forced: Array = []


## Die vier dieses Durchgangs. Hängt nur an der Zufallszahl, weil sich der Grundriss danach richtet (plan.gd).
static func four(value: int) -> Array:
	if not forced.is_empty():
		return forced.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([value,"vier"])
	var all: Array = present().map(func(row): return row.id)+PLACED
	while true:
		var pool := all.duplicate()
		var picks := []
		for i in MANY:
			picks.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
		if picks.any(func(id): return id not in PLACED and id not in STILL):
			return picks
	return []


static func rat(value: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([value,"rat"])
	return rng.randf()<0.03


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
