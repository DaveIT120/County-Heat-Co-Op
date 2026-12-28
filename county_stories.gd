extends RefCounted
## Nebenquests (kleine Geschichten besonderer Figuren) und Beziehungsquests (persönliche Bitte bei voller Zuneigung, dafür
## gibt es das Geschenk, das nur diese Figur hat). Schritte: meet = mit jemandem in einer Gasse reden, find = etwas aufheben,
## fight = Schläger loswerden, go = hingehen. Ablauf in county_quests.gd.

const CLASSES := {
	"main":["Hauptquest","#ff9d5c","Große Coups mit eigenen Szenen"],
	"side":["Nebenquest","#7fd4ff","Kleine Geschichten besonderer Leute"],
	"bond":["Beziehungsquest","#f08cc0","Persönliche Bitte, einmaliges Geschenk"],
	"hustle":["Nebenjob","#ffd23e","Schnelles Geld und XP"],
	"event":["Ereignis","#a8e08a","Passiert einfach, irgendwo in der Stadt"],
}
const ORDER := ["main","side","bond","hustle"]
## Welt-XP je Art
const WORLD := {"main":60,"side":25,"bond":30,"hustle":8}

const SIDE := {
	"enzo":["Die letzte Bohne","Jemand hat Enzos beste Bohnen geklaut. Seit zwei Stunden trinkt er Tee. Beeil dich.",520,60,[
		["meet","zeuge","Frag den Zeugen in der Gasse nach dem Sack"],["fight",2,"Die Kaffeediebe rücken die Bohnen nicht freiwillig raus"],["find","sack","Nimm den Sack mit den Bohnen"]]],
	"kohlhammer":["Tomatenkrieg","Ein fliegender Händler verkauft Gundas Tomaten. Mit ihrem Preisschild drauf.",460,55,[
		["go","","Sieh dir den Hinterhof an, in dem er verkauft"],["fight",2,"Seine Aufpasser haben etwas gegen Kundschaft"],["find","kiste","Bring die Kiste Tomaten zurück"]]],
	"schorsch":["Der verlorene Schraubenschlüssel","Schorschs Erbstück, Größe 17. Ohne den geht in der Werkstatt gar nichts, sagt er.",420,55,[
		["meet","bastler","Der Bastler in der Gasse hat ihn zuletzt ausgeliehen"],["find","werkzeug","Er hat ihn in einer anderen Gasse liegen lassen"]]],
	"ruth":["Alte Rechnung","Ein paar Halbstarke üben mit Ruths alter Scheibe. Sie will sie wiederhaben. Die Scheibe.",620,70,[
		["go","","Finde ihren Treffpunkt"],["fight",3,"Zeig ihnen, was Ruth mit „Anstand“ meint"],["find","scheibe","Nimm die Zielscheibe mit"]]],
	"zwirn":["Ein Knopf für die Ewigkeit","Fabrizio hat den Knopf verloren, der zwei Kriege überlebt hat. Oder drei.",400,50,[
		["meet","traeumer","Ein Spaziergänger will ihn gesehen haben"],["find","knopf","Such den Knopf in der Gasse"]]],
	"kassandra":["Die Karte, die fehlt","In Kassandras Kartenspiel fehlt der Mond. Ohne ihn sagt sie nur noch Montage voraus.",480,60,[
		["meet","orakel","Die Frau mit den Tauben weiß, wo der Mond ist"],["go","","Geh zu dem Ort, den sie genannt hat"],["find","karte","Heb die Karte auf"]]],
	"karat":["Falscher Glanz","Jemand verkauft Glas als Karat. Cassius nimmt das persönlich.",680,70,[
		["meet","kundin","Rede mit der betrogenen Kundin"],["fight",3,"Stell die Fälscher"],["find","schmuck","Sammle den falschen Schmuck ein"]]],
	"egon":["Unter Spannung","Egon hat sein Messgerät in einer Gasse vergessen. Es tickt. Das soll es nicht.",440,55,[
		["go","","Geh zu dem Ort, an dem Egon zuletzt gearbeitet hat"],["find","geraet","Nimm das tickende Messgerät. Vorsichtig."]]],
}
## Persönliche Bitten: Titel, Text, Schritte. %s = Name
const BOND := [
	["Ein Gefallen unter Freunden","%s bittet dich um etwas, das sonst niemand wissen darf: Ein Brief liegt in einer Gasse, und falsche Leute suchen ihn.",[["find","brief","Finde den Brief"],["fight",2,"Die falschen Leute sind schon da"]]],
	["Schatten von früher","Jemand aus der Vergangenheit von %s ist zurück. Finde heraus, was er will, und sorg dafür, dass er geht.",[["meet","bekannter","Rede mit dem alten Bekannten"],["fight",3,"Er hat Verstärkung mitgebracht"]]],
	["Das Erinnerungsstück","%s hat vor Jahren etwas verloren, das man nicht kaufen kann. Heute ist es wieder aufgetaucht.",[["meet","finder","Der Finder wartet in einer Gasse"],["go","","Folge seiner Beschreibung"],["find","andenken","Nimm das Andenken an dich"]]],
	["Einmal ehrlich sein","%s will sich bei jemandem entschuldigen, traut sich aber nicht. Du gehst vor.",[["meet","gekraenkt","Überbring die Entschuldigung"],["find","blumen","Hol die Blumen, die bestellt waren"]]],
]


static func roll_side(id: String) -> Dictionary:
	if not SIDE.has(id):
		return {}
	var story: Array = SIDE[id]
	return _make(id,"side",story[0],story[1],story[2],story[3],story[4],2)


static func roll_bond(id: String, who: String) -> Dictionary:
	var story: Array = BOND[absi(hash(id))%BOND.size()]
	return _make(id,"bond",story[0],story[1] % who,300,80,story[2],3)


static func _make(id: String, kind: String, title: String, text: String, reward: int, xp: int, steps: Array, stars: int) -> Dictionary:
	return {"type":"story","class":kind,"giver":id,"id":"%s_%s" % [kind,id],"title":title,"text":text,"stars":stars,"steps":steps.duplicate(true),"step":0,"stage":"way","ready":false,"reward":reward,"xp":xp,"x":0.0,"z":0.0}
