extends RefCounted
## Alle, die etwas verkaufen: Name, Auftreten und Sprüche. Modelle: art/blender/merchants.py → models/merchants.glb,
## Einbau in die Figur: merchant_rig.gd. Neue Händler hier eintragen und im Bauskript modellieren.
##
## swing: bewegliche Anhängsel {Teil: [Gelenk, Drehpunkt]}. Reihenfolge je Ort = Reihenfolge im Wechsel.

const Voices := preload("res://voice_bank.gd")
const PLACES := {
	"black":[&"kraehe",&"motte",&"qualm",&"silas"],
	"van":[&"eisenzoll",&"vito"],
	"guns":[&"donnerhall",&"ruth"],
	"clothing":[&"seidenstich",&"zwirn"],
	"market":[&"kohlhammer",&"konserven",&"kassandra"],
	"cafe":[&"enzo",&"valentina",&"zimt"],
	"jeweler":[&"karat",&"opalia"],
	"fuel":[&"oktan",&"doerte"],
	"garage":[&"schorsch",&"fritzi",&"achsbruch"],
	"dealer":[&"chrom",&"rabatt"],
	"paint":[&"neonfuchs"],
	## Verkauft nichts: baut in allen Werkstätten ein (workshop_service.gd).
	"mechanic":[&"bolle"],
	## Fahrer im Verkehr, die man zum Rennen herausfordern kann (street_race.gd).
	"racer":[&"nele",&"kalle",&"vera",&"toni"],
	## Kommt mit dem weißen Van, wenn der Strom weg ist (county_power.gd).
	"electrician":[&"egon"],
}
const HIPS := "Becken"
const Bosses := preload("res://bosses.gd")
const PEOPLE := {
	&"kraehe":{"name":"Corvus Nachtweyh","title":"„Die Krähe“ · Schwarzmarkt","skin":"#b98a6b","hair":"#1a1716","eyes":"#d9a441",
		"swing":{"Laterne":["Rumpf",Vector3(0.33,0.74,0.10)]},
		"greet":["Tritt näher, Fremder. Mein Rucksack ist schwer und die Nacht ist kurz.","Krah … Ich rieche Geld. Und Regen. Vor allem Geld.","Was suchst du? Ich hab es. Und wenn nicht, hat es bald jemand verloren."],
		"sale":["Eine weise Wahl. Die Krähen nicken.","Nimm es. Du hast mich nie gesehen."],"broke":["Mit leeren Taschen krächzt es sich schlecht."],"fear":["Flieg, alter Vogel, flieg!"]},
	&"motte":{"name":"Mutter Motte","title":"Schwarzmarkt","skin":"#dcb8a0","hair":"#c9c4bd","eyes":"#7fae5a",
		"greet":["Ach, mein Kleines. Komm ins Licht, da sehe ich dich besser.","Hast du gegessen? Nein? Dann nimm wenigstens etwas gegen die Nerven.","Meine Lieben flattern schon ganz aufgeregt. Sie mögen dich."],
		"sale":["Schön langsam nehmen, Schätzchen.","So ein braves Kind. Bezahlt sogar."],"broke":["Kein Geld? Ich nehme auch Pullover."],"fear":["Meine Motten! Du trittst auf meine Motten!"]},
	&"qualm":{"name":"Doktor Qualm","title":"Schwarzmarkt · Doktor von eigenen Gnaden","skin":"#c9b48e","hair":"#e8e6dc","eyes":"#8dff5a",
		"greet":["Hff … Perfekt! Eine Versuchsperson! Ich meine: Kundschaft!","Alles frisch gekocht. Bis auf das grüne. Das grüne lebt.","Allergien? Nein? Jetzt schon? Notiert."],
		"sale":["Nebenwirkungen bitte schriftlich!","Hff … Die Wissenschaft dankt."],"broke":["Ohne Fördermittel keine Forschung!"],"fear":["Nicht die Kanister! NICHT DIE KANISTER!"]},
	&"silas":{"name":"Silas Siebenfinger","title":"Schwarzmarkt · Ehrlicher Händler, Ehrenwort","skin":"#a8714d","hair":"#1d1716","eyes":"#6a4a2a",
		"swing":{"Uhrkette":["Rumpf",Vector3(-0.13,0.09,-0.172)]},
		"greet":["Freund! Bruder! Wie spät ist es? Egal, ich hab eine Uhr für dich.","Alles echt. Fast alles. Das meiste.","Zehn Finger hatte ich mal. Drei hab ich gut verkauft."],
		"sale":["Ein Vergnügen! Zähl ruhig nach. Deine Finger, meine ich.","Für dich fast geschenkt. Fast."],"broke":["Kein Geld? Schöne Uhr hast du da …"],"fear":["Ruhig, Freund! Wir finden einen Preis!"]},
	&"eisenzoll":{"name":"Olga Eisenzoll","title":"Schwarzmarkt · Zoll ist Zoll","skin":"#e0b496","hair":"#d8c07a","eyes":"#6f9ab0",
		"swing":{"Schluessel":[HIPS,Vector3(-0.205,0.045,-0.090)]},
		"greet":["Ware hinten rein, Klappe halten. Dann rechnen wir.","Ich nehme Gebühr. Wer fragt, zahlt doppelt.","Du bist drei Minuten zu spät. Ich habe es aufgeschrieben."],
		"sale":["Verbucht. Der Nächste.","Sauber gearbeitet. Das kommt nicht oft vor."],"broke":["Ein leerer Laderaum ist kein Geschäft."],"fear":["Das kommt auch ins Buch!"]},
	&"vito":{"name":"Vito Handschlag","title":"Schwarzmarkt · Ein Wort, ein Handschlag","skin":"#c48a62","hair":"#1b1716","eyes":"#4a3a2a",
		"greet":["Setz dich nicht. Steh da gut. Was hast du mir mitgebracht?","Meine Mutter fragt nach dir. Sie fragt auch nach dem Gold.","Wir sind Familie. Familie bekommt fünf Prozent weniger."],
		"sale":["Ein Handschlag, ein Geschäft. So macht man das.","Kauf dir was Schönes. Und einen Anzug."],"broke":["Du kommst mit leeren Händen? Zu mir?"],"fear":["Weißt du eigentlich, wer ich bin?"]},
	&"donnerhall":{"name":"Magnus Donnerhall","title":"County Guns · Waffenmeister","skin":"#d99a74","hair":"#b5471f","eyes":"#5f86a0",
		"greet":["HA! Kundschaft! Fass an, was schießt. Nur nicht in meine Richtung.","Den Arm? Selbst gebaut. Der alte war langsamer beim Nachladen.","Leise Waffen verkaufe ich auch. Aber ich verachte sie."],
		"sale":["Gute Wahl! Laut ist sie auch!","Pfleg sie gut. Sonst komme ich vorbei."],"broke":["Dafür kriegst du bei mir einen Händedruck. Mit dem Stahlarm."],"fear":["DAS hast du nicht wirklich gerade gemacht!"]},
	&"ruth":{"name":"Ruth Kaliber","title":"County Guns · Schützenkönigin im Ruhestand","skin":"#b87f5c","hair":"#c3c7c9","eyes":"#6b7f4a",
		"greet":["Tür zu, es zieht. Und nimm den Finger vom Abzug.","Dreihundert Meter, Gegenwind, Münze. Das war ein Dienstag.","Ich frage nicht, wofür. Ich frage nur, welches Kaliber."],
		"sale":["Atme aus, dann drück ab. Gern geschehen.","Die passt zu dir. Traurig, aber wahr."],"broke":["Spar dir das Geld zusammen und die Ausrede gleich mit."],"fear":["Kindchen, ich habe dich schon vor der Tür gezählt."]},
	&"seidenstich":{"name":"Madame Seidenstich","title":"County Clothing · Schneiderin","skin":"#ecc9b2","hair":"#2a1b2f","eyes":"#7a4a8a",
		"swing":{"Schere":[HIPS,Vector3(0.140,0.060,-0.185)]},
		"greet":["Mon dieu. Wer hat Ihnen das angetan? Und warum tragen Sie es noch?","Stillhalten. Ich messe nur. Die Nadel ist für die Unhöflichen.","Schwarz verzeiht alles. Blut zum Beispiel."],
		"sale":["Endlich sehen Sie aus wie jemand, vor dem man flieht.","Bitte nicht darin sterben. Der Stoff ist nicht von hier."],"broke":["Eleganz auf Kredit? Nein."],"fear":["Meine Seide! Barbar!"]},
	&"zwirn":{"name":"Fabrizio Zwirn","title":"County Clothing · Künstler","skin":"#8a5a3e","hair":"#17120f","eyes":"#3a2a1a",
		"greet":["Farbe! Sie brauchen Farbe! Oder wenigstens ein Taschentuch!","Ich habe von Ihnen geträumt. In Orange.","Dieser Knopf hier? Hat zwei Kriege überlebt. Drei, wenn man meine Schwiegermutter mitzählt."],
		"sale":["Bravo! Drehen Sie sich! Noch mal! Bravo!","Sie weinen? Nein? Ich schon."],"broke":["Kunst ist unbezahlbar. Das hier kostet trotzdem."],"fear":["Nicht das Nadelkissen! Au! AU!"]},
	&"kohlhammer":{"name":"Gunda Kohlhammer","title":"Marktleiterin","skin":"#e0a288","hair":"#a8562a","eyes":"#5a7a4a",
		"swing":{"Hammer":[HIPS,Vector3(0.262,0.030,-0.030)]},
		"greet":["Finger weg vom Obst! Erst kaufen, dann drücken.","Wer klaut, wird mariniert. Schönen guten Tag.","Iss mal was Ordentliches, du siehst aus wie eine Quittung."],
		"sale":["Passt so. Und grüß deine Mutter.","Mit Liebe geklopft."],"broke":["Kein Geld, kein Kohl."],"fear":["Na warte, wenn ich meinen Hammer finde!"]},
	&"konserven":{"name":"Konserven-Karl","title":"Kassierer · Bereit für alles","skin":"#d8a583","hair":"#8d8478","eyes":"#6a6a5a",
		"swing":{"Oeffner":[HIPS,Vector3(0.190,0.050,-0.140)]},
		"greet":["Psst. Kauf Bohnen. Viele Bohnen. Du wirst schon sehen.","Haltbar bis zum Ende. Und zwei Jahre darüber hinaus.","Das Radio sagt, alles sei gut. Genau DAS macht mir Sorgen."],
		"sale":["Kluger Mensch. Du kommst mit in den Bunker.","Eine Dose mehr zwischen dir und dem Abgrund."],"broke":["Geld ist bald wertlos. Aber heute noch nicht."],"fear":["Es geht los! ES GEHT LOS!"]},
	&"kassandra":{"name":"Kassandra Kasse","title":"Kassiererin und Orakel","skin":"#eedbd2","hair":"#15101c","eyes":"#8a5ac0",
		"greet":["Ich wusste, dass du kommst. Du nimmst Kaugummi.","Die Karten sagen: Turm, Tod, zwei Euro neunundneunzig.","Hast du eine Kundenkarte? Nein. Das habe ich gesehen."],
		"sale":["Es stand geschrieben. Auf dem Bon.","Behalte ihn. Du wirst ihn umtauschen wollen."],"broke":["Ich sehe … nichts. In deinem Geldbeutel."],"fear":["Den Teil habe ich leider übersprungen."]},
	&"enzo":{"name":"Enzo Schwarzbrand","title":"Barista · Zwanzig Jahre wach","skin":"#c9926c","hair":"#231a16","eyes":"#3a2a1a",
		"swing":{"Siebtraeger":[HIPS,Vector3(0.212,0.050,-0.040)]},
		"greet":["Espresso. Es gibt keine andere Antwort. Nächste Frage.","Milch? Nach elf Uhr? Raus. Nein, bleib. Aber schäm dich.","Dieser Kaffee hat schon Tote geweckt. Zweimal."],
		"sale":["Trinken Sie im Stehen. Wie ein Mensch.","Perfetto. Weinen ist erlaubt."],"broke":["Dann riech wenigstens dran. Gratis."],"fear":["Pass auf die Maschine auf! Die ist älter als du!"]},
	&"valentina":{"name":"Valentina Volldampf","title":"Barista unter Druck","skin":"#b97f5e","hair":"#ff3f8e","eyes":"#4a8a6a",
		"greet":["Neun Bar auf dem Rücken, null Geduld. Was darf's sein?","Wenn es pfeift, duck dich. Wenn nicht, bestell.","Entkoffeiniert? Ist das ein Schimpfwort?"],
		"sale":["Festhalten. Der kickt.","Läuft. Buchstäblich."],"broke":["Luft gibt's umsonst. Dampf nicht."],"fear":["Willst du wirklich auf den Kessel schießen?!"]},
	&"zimt":{"name":"Schwester Zimt","title":"Backt mit eiserner Hand","skin":"#7d4f38","hair":"#d9d4cc","eyes":"#4a3020",
		"greet":["Hände gewaschen? Zeig her. Die andere auch.","Nimm noch ein Stück. Das war keine Bitte.","In meinem Café wird nicht geflucht. Verdammt noch mal."],
		"sale":["Aufessen. Ich sehe alles.","So ist es brav."],"broke":["Dann spülst du ab."],"fear":["Junger Mensch! Das gibt eine Woche Nachsitzen!"]},
	&"karat":{"name":"Cassius Karat","title":"Juwelier · Vierundzwanzig davon","skin":"#6e4530","hair":"#120e0d","eyes":"#c79a3a",
		"greet":["Treten Sie ein, funkeln Sie mit.","Ich sehe zwei Dinge sofort: Fälschungen und Leute, die nicht zahlen.","Nichts anfassen. Atmen kostet auch."],
		"sale":["Es steht Ihnen. Fast so gut wie mir.","Ein Stück Ewigkeit. Keine Rücknahme."],"broke":["Vielleicht versuchen Sie es mit Glas."],"fear":["Nicht das Gesicht! Und nicht die Vitrine!"]},
	&"opalia":{"name":"Gräfin Opalia","title":"Verarmter Adel, teurer Geschmack","skin":"#f0d4c4","hair":"#8a2f1f","eyes":"#2f8a6a",
		"swing":{"Faecher":[HIPS,Vector3(-0.140,0.050,-0.200)]},
		"greet":["Man hat Sie nicht angekündigt. Wie erfrischend. Wie lästig.","Dieses Collier trug meine Urgroßmutter. Bis zum Schafott.","Sprechen Sie leise. Die Smaragde schlafen."],
		"sale":["Wir sind entzückt. Mäßig.","Es verlässt nun die Familie. Schnell, bevor ich es mir anders überlege."],"broke":["Armut ist ansteckend. Abstand, bitte."],"fear":["Wachen! Ach ja. Entlassen. 1789."]},
	&"oktan":{"name":"Otto Oktan","title":"Tankwart seit immer","skin":"#d6956f","hair":"#8a8378","eyes":"#5a7a9a",
		"swing":{"Zapfhahn":[HIPS,Vector3(0.232,0.060,-0.050)]},
		"greet":["Volltanken? Oder nur gucken, wie die Zahlen steigen?","Rauchen verboten. Ich darf das. Ich kenn mich aus.","Früher hat der Liter nix gekostet. Und wir waren trotzdem pleite."],
		"sale":["Gute Fahrt. Bremsen nicht vergessen.","Passt. Und lass den Deckel nicht aufm Dach."],"broke":["Schieben ist gesund."],"fear":["Nicht schießen! Hier ist ALLES Benzin!"]},
	&"doerte":{"name":"Diesel-Dörte","title":"Nachtschicht · Motorradclub Rußpartikel","skin":"#e2ac8e","hair":"#e0c04a","eyes":"#7a5a3a",
		"swing":{"Kette":[HIPS,Vector3(0.150,0.045,-0.150)]},
		"greet":["Na, Süßer? Falscher Fahrstreifen oder richtiger Hunger?","Bockwurst ist von heute. Welches Heute, sag ich nicht.","Meine Maschine steht draußen. Schau sie an und du zahlst."],
		"sale":["Rein damit und Gas.","Fahr, als hättest du geklaut. Hast du ja."],"broke":["Dann putz die Scheiben."],"fear":["Mädels! Wir haben hier ein Problem!"]},
	&"schorsch":{"name":"Schrauben-Schorsch","title":"Meister der Werkstatt","skin":"#cf9a78","hair":"#5b4636","eyes":"#4a5a6a",
		"greet":["Hmm. Klingt teuer. Hat er überhaupt schon ein Geräusch gemacht?","Das hält. Und wenn nicht, war es das Teil daneben.","Wer hat DAS denn repariert? Ach so. Ich."],
		"sale":["Fertig. Zwei Schrauben sind übrig, das ist normal.","Fährt wieder. Bremst fast."],"broke":["Für das Geld schaue ich es böse an."],"fear":["Leg das weg! Das ist kalibriert!"]},
	&"fritzi":{"name":"Fritzi Funkenflug","title":"Schraubt schneller als ihr Schatten","skin":"#f0c4a4","hair":"#ff7a1f","eyes":"#2fae9a",
		"swing":{"Lappen":[HIPS,Vector3(-0.100,0.050,0.145)]},
		"greet":["Hi! Nichts anfassen! Doch, das! Nein! ZU SPÄT!","Der Motor kann mehr. Er weiß es nur noch nicht.","Wenn es raucht, ist es glücklich!"],
		"sale":["Zack! Plus dreißig Pferde! Vielleicht zweiunddreißig!","Knall rechnet man nicht zurück!"],"broke":["Och. Und ich hatte schon so eine Idee!"],"fear":["Das war MEIN Lieblingsschlüssel!"]},
	&"achsbruch":{"name":"Iwan Achsbruch","title":"Braucht keinen Wagenheber","skin":"#d9a080","hair":"#3a2a20","eyes":"#6a5a4a",
		"greet":["Auto kaputt? Ich hebe. Du schraubst. Nein. Ich mache beides.","Reifen ist wie Brot. Rund. Schwarz. Gesund.","Kleine Reparatur. Große Rechnung. So ist Leben."],
		"sale":["Gut. Fahr. Nicht gegen Wand.","Stark. Wie Iwan."],"broke":["Kein Geld. Dann trägst du Motor. Bis Abend."],"fear":["Jetzt Iwan ist traurig. Das ist schlecht für dich."]},
	&"nele":{"name":"Nitro-Nele","title":"Straßenrennen · Startnummer 7","skin":"#e2b196","hair":"#ff2f8f","eyes":"#35b8e0",
		"greet":["Schöne Karre. Fährt die auch, oder steht die nur?","Grün heißt los. Gelb heißt auch los.","Anschnallen, Süßer. Nicht für dich. Für dein Ego."],
		"sale":["Okay. OKAY. Das war sauber. Nimm das Geld, bevor ich heule.","Du hast geschummelt. Ich weiß nur noch nicht, wie."],"broke":["Bleib dran! Ach nein, konntest du ja nicht.","Ich hab hinten extra ein Rücklicht für dich."],"fear":["Finger weg von meiner Lachgasflasche!"]},
	&"kalle":{"name":"Kolben-Kalle","title":"Straßenrennen · Acht Zylinder, null Zweifel","skin":"#d9946e","hair":"#c99a4a","eyes":"#5a7a9a",
		"greet":["Hör mal hin. Das ist kein Klappern, das ist Vorfreude.","Von hier bis da hinten. Verlierer geht zu Fuß. Symbolisch.","Meine Mudda hat mich im dritten Gang geboren."],
		"sale":["Respekt. Den Umschlag hast du dir verdient.","Muss an den Zündkerzen liegen. Muss."],"broke":["So macht man das mit Hubraum!","Weine ruhig. Aber nicht auf den Lack."],"fear":["Ey! Nicht den Kolben!"]},
	&"vera":{"name":"Vera Vollgas","title":"Straßenrennen · Königin der Ausfallstraße","skin":"#c98f70","hair":"#1a1a20","eyes":"#3a7a5a",
		"swing":{"Schal":["Rumpf",Vector3(0.085,0.425,0.125)]},
		"greet":["Du darfst neben mir halten. Das ist schon eine Ehre.","Eine Königin bremst nicht. Sie lässt bremsen.","Knie nieder oder gib Gas."],
		"sale":["Behalte das Geld. Die Krone bleibt hier.","Einmal. Das passiert genau einmal."],"broke":["Untertan.","Deine Rückleuchten hätte ich gern mal gesehen. Von vorn."],"fear":["Man fasst eine Königin nicht an!"]},
	&"toni":{"name":"Turbo-Toni","title":"Straßenrennen · Amore und Ladedruck","skin":"#b97a52","hair":"#15110f","eyes":"#4a3020",
		"greet":["Ciao Bello! Siehst du die Brille? Darin siehst du dich verlieren.","Ich fahre nicht schnell. Die Stadt ist nur sehr langsam.","Kleines Rennen? Ich hab noch Pasta auf dem Herd."],
		"sale":["Madonna! Nimm, nimm! Und sag es nicht meiner Mutter.","Die Pasta ist jetzt auch verkocht."],"broke":["Ciao ciao, Schnecke!","Der Turbo grüßt. Von ganz weit vorn."],"fear":["Nicht das Hemd! Das ist Leopard! Fast!"]},
	&"egon":{"name":"Egon Kurzschluss","title":"Elektriker · Steht unter Strom","skin":"#dba383","hair":"#6b6560","eyes":"#5a8ab0",
		"swing":{"Zange":[HIPS,Vector3(0.190,0.000,-0.060)]},
		"greet":["Rot auf Rot, Schwarz auf … ups.","Wer hat denn hier wieder am Kasten gespielt?","Keine Sorge. Mich hat's erst elfmal erwischt."],
		"sale":["So. Licht an. Rechnung kommt."],"broke":["Ohne Strom keine Musik. Ohne Geld kein Strom."],"fear":["Ich bin nur der Elektriker! ICH BIN NUR DER ELEKTRIKER!"]},
	&"bolle":{"name":"Bolle Bremsbacke","title":"Mechaniker · Hände wie Schraubstöcke","skin":"#cf9272","hair":"#3b2a1e","eyes":"#4a5a4a",
		"swing":{"Lappen":[HIPS,Vector3(-0.150,0.040,0.140)]},
		"greet":["Nicht reden, ich höre dem Motor zu.","Finger weg, das ist heiß. Das auch."],
		"sale":["Fertig. Das Klappern jetzt ist Absicht.","So. Die Schraube hier war übrig. Schenk ich dir.","Läuft wie geschmiert. Ist auch frisch geschmiert.","Erledigt. Fahr vorsichtig. Haha. Nein, im Ernst."],
		"broke":["Umsonst mach ich nur Geräusche."],"fear":["Ich bin nur der Mechaniker!"]},
	&"chrom":{"name":"Rocky Chrom","title":"Autohaus · Der König der Anzahlung","skin":"#c98a62","hair":"#1a1412","eyes":"#3a2a1a",
		"swing":{"Autoschluessel":[HIPS,Vector3(0.150,0.030,-0.150)]},
		"greet":["Baby, dieser Wagen hat auf dich gewartet. Seit 1974.","Ein Vorbesitzer. Rentner. Fuhr nur nachts vor der Polizei weg.","Setz dich rein. Riechst du das? Das ist Freiheit. Und ein bisschen Fisch."],
		"sale":["Ja! JA! Hüftschwung! Verkauft!","Willkommen in der Familie, Baby."],"broke":["Raten, Baby! Es gibt immer Raten!"],"fear":["Nicht die Haare! Alles, nur nicht die Haare!"]},
	&"rabatt":{"name":"Ricarda Rabatt","title":"Autohaus · Abteilung Letztes Angebot","skin":"#e6b898","hair":"#f0dc9a","eyes":"#4a7ab0",
		"swing":{"Preisschild":["UnterarmR",Vector3(0.074,-0.140,0.0)]},
		"greet":["Nur heute! Nur jetzt! Nur Sie! Moment, ich habe noch einen in der Leitung.","Minus zwanzig Prozent auf alles, was plus dreißig war!","Sie zögern. Ich höre das. Unterschreiben Sie, dann hört es auf."],
		"sale":["Abschluss! Nächster!","Glückwunsch. Umtausch ausgeschlossen, Fußnote sieben."],"broke":["Dann reden wir über Ihre Niere. Finanziell, meine ich."],"fear":["Das wird eine sehr schlechte Bewertung!"]},
	&"neonfuchs":{"name":"Neonfuchs","title":"Lack & Chrom · Niemand kennt sein Gesicht","skin":"#caa07c","hair":"#ff7a2a","eyes":"#5affea",
		"swing":{"Schwanz":[HIPS,Vector3(0,0.030,0.150)]},
		"greet":["Fahr rein. Licht an, Welt aus.","Grau ist keine Farbe. Grau ist Aufgeben.","Die Bullen suchen ein rotes Auto? Dann ist deins jetzt türkis."],
		"sale":["Frisch wie der Morgen nach dem Bruch.","Nicht anfassen. Zehn Minuten. Mindestens."],"broke":["Ohne Kohle nur Grundierung."],"fear":["Schuss auf Sprühdosen? Kreativ. Dumm, aber kreativ."]},
}


static func of(place: String) -> Array:
	return PLACES.get(place,[])


## Wer heute wo steht: Läden derselben Art wechseln sich ab, jeden Tag rückt einer weiter.
static func at_work(place: String, ordinal: int, day: int) -> StringName:
	var list := of(place)
	return list[posmod(ordinal+day,list.size())] if not list.is_empty() else &""


static func person(id: StringName) -> Dictionary:
	return PEOPLE[id] if PEOPLE.has(id) else Bosses.person(id)


## Haut, Haare und Augen einer Figur mit eigenem Modell (Baukasten: gang_looks.gd).
static func face(appearance: Dictionary) -> Dictionary:
	return appearance.tints if appearance.has("tints") else person(appearance.merchant)


static func line(id: StringName, mood: String) -> String:
	var lines: Array = person(id).get(mood,[])
	var fresh := Voices.fresh_line("händler_"+str(id),lines)
	if fresh=="":
		return ""
	Voices.first_time("händler_"+str(id),fresh)
	return "„%s“" % fresh


static func identity(id: StringName, base: Dictionary) -> Dictionary:
	var who := person(id)
	var result := base.duplicate()
	result.merge({"owner":who.name,"description":who.title,"merchant":id,"appearance":{"merchant":id,"cut":2}},true)
	return result


## Der nächste Händler vor dem eigenen Spieler sagt etwas Passendes.
static func react(tree: SceneTree, at: Vector3, mood: String) -> void:
	var best: Node3D = null
	var reach := 8.0*8.0
	for rig: Node3D in tree.get_nodes_in_group("merchant"):
		var gap := rig.global_position.distance_squared_to(at)
		if rig.is_visible_in_tree() and gap<reach:
			reach = gap
			best = rig
	if best:
		if mood!="deal":
			best.speak(mood)
		if mood in ["sale","deal"] and tree.current_scene and tree.current_scene.get("quests"):
			tree.current_scene.quests.gain(str(best.id),"deal")
