extends RefCounted
## Alle Bosse der Viertel: Aussehen, Auftritt, Waffe und eigene Fähigkeit. Modelle: art/blender/bosses.py →
## models/bosses.glb, Einbau in die Figur: merchant_rig.gd, Fähigkeiten: boss_powers.gd, Vergabe: county_gangs.gd.
##
## temper: Haltung beim Auftritt (county_gangs.gd perform). power: Fähigkeit. cry: Ruf, bevor sie kommt.
## swing: bewegliche Anhängsel {Teil: [Gelenk, Drehpunkt]}.

const PEOPLE := {
	&"zahnarzt":{"kind":"gang","crew":"Praxis Schmerz","name":"Dr. Karies","title":"Bohrt ohne Betäubung","skin":"#d9b7a0","hair":"#1d1a18","eyes":"#58e0c8",
		"temper":"zange","gun":&"heavy_pistol","health":420,"power":"drill",
		"lines":["Mund auf. Das wird jetzt GANZ schrecklich wehtun.","Wann waren Sie zuletzt bei der Vorsorge? Zu spät."],"cry":["Weit aufmachen!","Einmal AAAAH sagen!"]},
	&"napalm":{"kind":"gang","crew":"Kaffeekränzchen Inferno","name":"Tante Napalm","title":"Kaffee, Kuchen, Flächenbrand","skin":"#e0b8a0","hair":"#b9b4ae","eyes":"#ff7a1e",
		"temper":"tadel","gun":&"machine_pistol","health":440,"power":"flame",
		"lines":["Kind, du siehst ja ganz durchgefroren aus. Das haben wir gleich.","Wer nicht aufisst, wird aufgewärmt!"],"cry":["Vorsicht, heiß und fettig!","Der Ofen ist vorgeheizt!"]},
	&"beton":{"kind":"gang","crew":"Kolonne Beton","name":"Lady Beton","title":"Härter als jede Baustelle","skin":"#b98465","hair":"#e8e0c8","eyes":"#8a8a84",
		"temper":"laut","gun":&"pump_shotgun","health":560,"power":"slam",
		"lines":["Du wirst ein schönes Fundament.","Ich bin keine Mauer. Mauern kann man überwinden."],"cry":["ERDBEBEN!","Runter auf den Boden!"]},
	&"schrott":{"kind":"gang","crew":"Königreich Schrott","name":"König Schrott","title":"Herrscher der Presse","skin":"#c08a68","hair":"#8a3f18","eyes":"#ffd24a",
		"temper":"laut","gun":&"pump_shotgun","health":520,"power":"batteries",
		"lines":["Knie nieder vor der Krone! SIE IST AUS EDELSTAHL!","Dein Auto? Meins. Deine Schuhe? Meine. Du? Würfel."],"cry":["Fang die Batterie!","Rückruf-Aktion!"]},
	&"disko":{"kind":"gang","crew":"Klub Herzstillstand","name":"DJ Herzstillstand","title":"Letzter Tanz garantiert","skin":"#7a4a32","hair":"#1b1318","eyes":"#ff2fb0",
		"temper":"tanz","gun":&"machine_pistol","health":400,"power":"flash",
		"lines":["Diese Nummer widme ich dir. Sie heißt STILLE.","Hände hoch! Nein, nicht deshalb. Zum BEAT!"],"cry":["LICHTSHOW!","Jetzt kommt der DROP!"]},
	&"metzger":{"kind":"gang","crew":"Schlachthof Block 9","name":"Der Metzger von Block 9","title":"Heute frisch im Angebot","skin":"#e39a94","hair":"#3a2a26","eyes":"#ff3a1e",
		"temper":"zange","gun":&"heavy_pistol","health":540,"power":"hook","swing":{"Haken":["Becken",Vector3(0.235,0.040,0.0)]},
		"lines":["Darf es ein bisschen mehr sein?","Ich rieche Filet."],"cry":["Komm mal an die Theke!","An den Haken mit dir!"]},
	&"imkerin":{"kind":"gang","crew":"Der Schwarm","name":"Die Imkerin","title":"Mutter von 40.000","skin":"#c99a74","hair":"#e0a02a","eyes":"#f0a51e",
		"temper":"tadel","gun":&"lever_rifle","health":400,"power":"bees","swing":{"Rauch":["Becken",Vector3(-0.215,0.050,0.0)]},
		"lines":["Pssst. Hörst du sie summen? Sie summen deinen Namen.","Meine Mädchen haben Hunger. Und du riechst so süß."],"cry":["Fliegt, meine Schönen!","Holt euch den Nektar!"]},
	&"puppe":{"kind":"gang","crew":"Theater der Fäden","name":"Der Puppenspieler","title":"Alle tanzen an seinen Fäden","skin":"#f2ece2","hair":"#17151c","eyes":"#c2182c",
		"temper":"faeden","gun":&"heavy_pistol","health":380,"power":"doubles","swing":{"Marionette":["Becken",Vector3(0.200,0.060,-0.080)]},
		"lines":["Welcher von uns ist echt? Ich vergesse es selbst manchmal.","Du bewegst dich so hölzern. Darf ich?"],"cry":["Vorhang auf!","Such mich!"]},
	&"taucher":{"kind":"gang","crew":"Mannschaft Tiefsee","name":"Käpt'n Tiefsee","title":"Aus dem Hafenbecken","skin":"#c9a08a","hair":"#c8c4bc","eyes":"#5fe0c8",
		"temper":"alt","gun":&"lever_rifle","health":520,"power":"ink","swing":{"Anker":["Becken",Vector3(-0.225,0.060,0.020)]},
		"lines":["Da unten ist es still. Ich zeig es dir.","Mein Tintenfisch mag dich nicht. Er heißt Uwe."],"cry":["Uwe, TINTE!","Alle Mann unter Wasser!"]},
	&"shogun":{"kind":"gang","crew":"Clan der Reihe 3","name":"Der Shogun von Reihe 3","title":"Ehre, Stahl und Halteverbot","skin":"#d8ac88","hair":"#17151a","eyes":"#c41e24",
		"temper":"klinge","gun":&"heavy_pistol","health":460,"power":"dash",
		"lines":["Du hast mir die Vorfahrt genommen. Dafür gibt es nur eine Strafe.","Mein Schwert ist aus einem Stoppschild. Halte dich daran."],"cry":["STOPP!","Vorfahrt ACHTEN!"]},
	&"tornado":{"kind":"gang","crew":"Stall El Tornado","name":"El Tornado","title":"Ungeschlagen auf dem Parkplatz","skin":"#a9683f","hair":"#1550b8","eyes":"#ffffff",
		"temper":"muskeln","gun":&"machine_pistol","health":540,"power":"throw","swing":{"UmhangL":["Rumpf",Vector3(-0.115,0.430,0.165)],"UmhangR":["Rumpf",Vector3(0.115,0.430,0.165)]},
		"lines":["OLÉ! In der linken Ecke: ICH! In der rechten Ecke: DEIN GRAB!","Der Gürtel bleibt hier. Du auch."],"cry":["TORNADOOOO!","Vom obersten Seil!"]},
	&"ratten":{"kind":"gang","crew":"Kinder der Kanäle","name":"Die Ratten-Kaiserin","title":"Alles unter der Straße gehört ihr","skin":"#cfc4a8","hair":"#4a4a3e","eyes":"#b8d84a",
		"temper":"irre","gun":&"pump_shotgun","health":400,"power":"rats","swing":{"Kaefig":["Becken",Vector3(-0.205,0.045,-0.060)]},
		"lines":["Meine Kinder haben deine Schuhe schon gefressen. Schau runter.","Hihihi … Friedhelm hier mag am liebsten Ohren."],"cry":["Fresst, meine Kinder!","Friedhelm, FASS!"]},
	&"bulldogge":{"kind":"police","crew":"Zwinger-Einheit","name":"Hauptmann Bulldogge","title":"Lässt nicht mehr los","skin":"#c9967a","hair":"#2a2420","eyes":"#ff3a2a",
		"temper":"laut","gun":&"pump_shotgun","health":560,"power":"charge",
		"lines":["AUS! PLATZ! Das war ein BEFEHL!","Ich habe drei Türen heute. Du bist die vierte."],"cry":["FASS!","ICH KOMM DURCH!"]},
	&"splitter":{"kind":"police","crew":"Regiment Splitter","name":"Oberst Splitter","title":"Hat drei Kriege gewonnen und einen Arm verloren","skin":"#b98a6c","hair":"#b8b8b4","eyes":"#6f86a0",
		"temper":"salut","gun":&"full_rifle","health":460,"power":"strike",
		"lines":["Rekrut! Du stehst auf meinem Zielkreuz.","Frühstück um sechs. Artillerie um sieben. Es ist sieben."],"cry":["Feuer auf meine Koordinaten!","Artillerie! Köpfe runter!"]},
	&"frost":{"kind":"police","crew":"Kommissariat Eis","name":"Kommissarin Frost","title":"Kalte Fälle, kältere Handschellen","skin":"#e6d6d0","hair":"#dff2ff","eyes":"#6ac8f0",
		"temper":"kalt","gun":&"light_carbine","health":400,"power":"freeze","swing":{"Schellen":["Becken",Vector3(-0.200,0.030,-0.090)]},
		"lines":["Sie haben das Recht zu frieren.","Ich zähle bis drei. Zwei hab ich schon."],"cry":["Keine Bewegung.","Einfrieren!"]},
	&"blattgold":{"kind":"rich","crew":"Haus Blattgold","name":"Baron Blattgold","title":"Besitzt sogar deine Hausnummer","skin":"#e8b83a","hair":"#c98f1e","eyes":"#ffffff",
		"temper":"showman","gun":&"double_revolver","health":360,"power":"summon",
		"lines":["Alles hat einen Preis. Deiner ist gerade gefallen.","Nicht das Jackett! Das ist aus einem Kirchturm!"],"cry":["Personal! PERSONAL!","Hundert Mille für den, der ihn trifft!"]},
	&"contessa":{"kind":"rich","crew":"Hofstaat Nerz","name":"Contessa Nerz","title":"Und ihr Pudel Attila","skin":"#e8c4b0","hair":"#c42a1e","eyes":"#7fae5a",
		"temper":"diva","gun":&"double_revolver","health":340,"power":"poodles","swing":{"Tasche":["UnterarmL",Vector3(0,-0.190,0.0)]},
		"lines":["Weißt du, was ein Teppich kostet, auf dem Blut war?","Attila hat seit Dienstag nichts gegessen. Armer Schatz."],"cry":["Attila! Mittagessen!","Ihr Lieben, FASS!"]},
	&"treibjagd":{"kind":"rich","crew":"Jagdgesellschaft Treibjagd","name":"Graf von Treibjagd","title":"Die Saison ist eröffnet","skin":"#d8a88c","hair":"#7a3a1e","eyes":"#8a5a2a",
		"temper":"klinge","gun":&"lever_rifle","health":380,"power":"antlers","swing":{"Horn":["Becken",Vector3(0.205,0.050,0.0)]},
		"lines":["Lauf. Bitte. Sonst ist es kein Sport.","Über meinem Kamin ist noch genau ein Platz frei."],"cry":["HALALI!","Aufs Geweih!"]},
}


static func person(id: StringName) -> Dictionary:
	return PEOPLE.get(id,{})


## Noch freie Bosse dieser Art. Wer schon ein Viertel führt oder gerade erst gefallen ist, kommt nicht dran.
static func pick(kind: String, taken: Array, rng: RandomNumberGenerator) -> StringName:
	var pool: Array = PEOPLE.keys().filter(func(id): return PEOPLE[id].kind==kind)
	var fresh: Array = pool.filter(func(id): return not id in taken and not str(id) in taken)
	if fresh.is_empty():
		fresh = pool
	return fresh[rng.randi_range(0,fresh.size()-1)]
