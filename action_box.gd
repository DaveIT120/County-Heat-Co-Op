extends Control
## Was die Benutzen-Taste hier tut: ein durchsichtig grauer Kasten mit Rand, darin je Möglichkeit ein Zeichen
## (Hand, Schlüssel, Tür …), die Taste und ein Wort. Gibt es mehrere, ist eine hell; das Mausrad wechselt.
##
## Gezeichnet wird nur neu, wenn sich der Inhalt ändert.

const ROW := 34.0
const PAD := 7.0
const FONT_SIZE := 15
const INK := Color("#f3f5f4")
const DIM := Color("#b4bbbb")
## Zeichen nach Stichwort, von oben nach unten.
const SIGNS := [
	["hand","nehmen|aufnehmen|aufheben|herausholen|abhängen|zerschlagen"],
	["skull","hinrichten"],
	["knife","lautlos|töten|kehle|würgen|ausschalten|niederschlagen"],
	["body","leiche"],
	["drop","wischen|wegwischen"],
	["alert","einschüchtern"],
	["key","knacken|dietrich|schloss|schließfach|aufschließen|kurzschließen|tresorcode|codetafel|kombination"],
	["throw","werfen"],
	["down","ablegen|abstellen"],
	["cut","schneiden|manipulieren|austricksen|umlenken|lahmlegen|kabel|abschrauben|kappen"],
	["talk","sprechen|reden"],
	["coin","waffe lackieren|kaufen|verkauf|katalog|laden|schwarzmarkt|bestellen|beute"],
	["wheel","einsteigen|aussteigen|besteigen|fahrer|motor|scheinwerfer|radio|taxi|hubschrauber|landen|anhalten|reifen|teil am auto|werkstatt|lackieren|reparieren"],
	["box","kofferraum|handschuhfach|tasche|kiste|paket|schublade|fach|schrank|tresor|truhe"],
	["lift","aufzug|etage|stock|treppe|ebene"],
	["seat","hinsetzen|setzen|schlafen|aufstehen|platz"],
	["screen","pc|terminal|computer|kamera|karte|bildschirm|hacken"],
	["door","tür|tor|betreten|verlassen|öffnen|schließen|eingang|ausgang|zurück"],
]
static var _words := {}

var rows: Array = []
var chosen := 0
var _shown := ""


## Zerlegt „[E] Tür öffnen     [F] Einschüchtern“ in Zeilen {key,text}. Ohne Taste ist es nur ein Hinweis.
static func parse(text: String) -> Array:
	var result := []
	var rest := text.strip_edges()
	while not rest.is_empty():
		var open := rest.find("[")
		var close := rest.find("]",open) if open>=0 else -1
		if open<0 or close<0:
			result.append({"key":"","text":rest.strip_edges().trim_suffix("·").strip_edges()})
			break
		var before := rest.substr(0,open).strip_edges().trim_suffix("·").strip_edges()
		if not before.is_empty():
			result.append({"key":"","text":before})
		var next := rest.find("[",close)
		var words := (rest.substr(close+1,next-close-1) if next>=0 else rest.substr(close+1)).strip_edges()
		result.append({"key":rest.substr(open+1,close-open-1),"text":words.trim_suffix("·").strip_edges()})
		rest = rest.substr(next) if next>=0 else ""
	return result.filter(func(row): return row.text!="" or row.key!="")


static func sign_for(text: String) -> String:
	if _words.has(text):
		return _words[text]
	var low := text.to_lower()
	var found := "hand"
	for entry in SIGNS:
		if Array(String(entry[1]).split("|")).any(func(word): return low.contains(word)):
			found = entry[0]
			break
	if _words.size()>400:
		_words.clear()
	_words[text] = found
	return found


## index: welche Zeile die Benutzen-Taste auslöst.
func show_rows(next: Array, index := 0) -> void:
	var key := "%d|" % index
	for row in next:
		key += "%s/%s/%s|" % [row.get("key",""),row.text,row.get("sign","")]
	if key==_shown:
		return
	_shown = key
	rows = next
	chosen = index
	queue_redraw()


func show_text(text: String) -> void:
	show_rows(parse(text))


func _draw() -> void:
	if rows.is_empty():
		return
	var font := ThemeDB.fallback_font
	var choices := 0
	var widest := 0.0
	for row in rows:
		choices += int(row.get("id",&"")!=&"")
		widest = maxf(widest,_width(font,row))
	var many := choices>1
	var wide := widest+PAD*2.0+(18.0 if many else 0.0)
	var tall := ROW*rows.size()+PAD*2.0-4.0
	var at := Vector2(roundf((size.x-wide)*0.5),0)
	draw_rect(Rect2(at,Vector2(wide,tall)),Color(0.26,0.29,0.30,0.55))
	draw_rect(Rect2(at,Vector2(wide,tall)),Color(0.80,0.84,0.84,0.72),false,1.5)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var top := at+Vector2(PAD,PAD+ROW*i-2.0)
		var lit: bool = i==chosen or row.get("id",&"")==&""
		if many and i==chosen:
			draw_rect(Rect2(top-Vector2(3,0),Vector2(wide-PAD*2.0+6.0-18.0,ROW)),Color(1,1,1,0.15))
			draw_rect(Rect2(top-Vector2(3,0),Vector2(wide-PAD*2.0+6.0-18.0,ROW)),Color(1,1,1,0.55),false,1.0)
		var ink := INK if lit or not many else DIM
		var x := top.x+3.0
		if row.key!="" or row.get("sign","")!="":
			var tile := Rect2(x,top.y+4.0,26,26)
			draw_rect(tile,Color(0.05,0.07,0.08,0.55))
			draw_rect(tile,Color(ink,0.55),false,1.0)
			_sign(row.get("sign","") if row.get("sign","")!="" else sign_for(row.text),tile.position,ink)
			x += 34.0
		if row.key!="":
			var cap := font.get_string_size(row.key,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE-1).x
			draw_rect(Rect2(x,top.y+7.0,cap+12.0,20),Color(ink,0.92))
			draw_string(font,Vector2(x+6.0,top.y+22.0),row.key,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE-1,Color("#1c2224"))
			x += cap+20.0
		draw_string(font,Vector2(x+1,top.y+23.0),row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,Color(0,0,0,0.6))
		draw_string(font,Vector2(x,top.y+22.0),row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,ink)
	if many:
		# Mausrad: Pfeil hoch, Rad, Pfeil runter.
		var c := Vector2(at.x+wide-14.0,tall*0.5)
		draw_colored_polygon(PackedVector2Array([c+Vector2(-5,-13),c+Vector2(5,-13),c+Vector2(0,-19)]),INK)
		draw_colored_polygon(PackedVector2Array([c+Vector2(-5,13),c+Vector2(5,13),c+Vector2(0,19)]),INK)
		draw_rect(Rect2(c-Vector2(4,8),Vector2(8,16)),INK,false,1.5)
		draw_line(c-Vector2(0,5),c-Vector2(0,1),INK,1.5)


func _width(font: Font, row: Dictionary) -> float:
	var result := font.get_string_size(row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x+6.0
	if row.key!="" or row.get("sign","")!="":
		result += 34.0
	if row.key!="":
		result += font.get_string_size(row.key,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE-1).x+20.0
	return result


## Zeichen in einem Feld von 26 Pixeln.
func _sign(kind: String, at: Vector2, ink: Color) -> void:
	var line := func(points: Array, width := 2.0) -> void:
		var moved := PackedVector2Array()
		for point in points:
			moved.append(at+point)
		draw_polyline(moved,ink,width,true)
	var fill := func(points: Array) -> void:
		var moved := PackedVector2Array()
		for point in points:
			moved.append(at+point)
		draw_colored_polygon(moved,ink)
	match kind:
		"hand":
			for i in 4:
				draw_rect(Rect2(at+Vector2(8.0+i*3.2,[7,5,6,8][i]),Vector2(2.5,8)),ink)
			fill.call([Vector2(8,13),Vector2(20.6,13),Vector2(20,18),Vector2(17,22),Vector2(11,22),Vector2(7.5,18)])
			line.call([Vector2(9,18),Vector2(4.5,12.5)],3.0)
		"key":
			draw_arc(at+Vector2(8.5,13),4.0,0,TAU,16,ink,2.4,true)
			line.call([Vector2(12.5,13),Vector2(22,13)],2.6)
			line.call([Vector2(20.5,13),Vector2(20.5,18)],2.4)
			line.call([Vector2(16.5,13),Vector2(16.5,17)],2.4)
		"door":
			draw_rect(Rect2(at+Vector2(7,4),Vector2(12,18)),ink,false,2.0)
			fill.call([Vector2(8,5),Vector2(15,8),Vector2(15,24),Vector2(8,21)])
			draw_circle(at+Vector2(13,15),1.2,Color("#1c2224"))
		"skull":
			draw_circle(at+Vector2(13,11.5),7.0,ink)
			draw_rect(Rect2(at+Vector2(9.5,16),Vector2(7,5.5)),ink)
			for x in [10.2,15.8]:
				draw_circle(at+Vector2(x,12),1.9,Color("#14181a"))
			for x in [11.8,14.2]:
				draw_line(at+Vector2(x,18),at+Vector2(x,21.5),Color("#14181a"),1.0)
		"knife":
			fill.call([Vector2(21,4),Vector2(22,8),Vector2(13,17),Vector2(10,14)])
			line.call([Vector2(9,12.5),Vector2(14.5,18)],2.0)
			line.call([Vector2(10.5,16.5),Vector2(5,22)],3.4)
		"body":
			draw_circle(at+Vector2(5.5,15),2.8,ink)
			line.call([Vector2(9,16),Vector2(22,18)],4.0)
			line.call([Vector2(12,15),Vector2(15,9)],2.0)
			line.call([Vector2(3,22),Vector2(23,22)],1.4)
		"drop":
			draw_circle(at+Vector2(13,16),5.2,ink)
			fill.call([Vector2(8.3,14),Vector2(13,4),Vector2(17.7,14)])
		"alert":
			fill.call([Vector2(11,4),Vector2(15,4),Vector2(14.2,16),Vector2(11.8,16)])
			draw_circle(at+Vector2(13,20),2.0,ink)
		"throw":
			draw_circle(at+Vector2(6.5,19),2.8,ink)
			draw_arc(at+Vector2(13,19),7.5,PI*1.08,PI*1.75,14,ink,2.0,true)
			fill.call([Vector2(16.5,9.5),Vector2(22.5,16),Vector2(14.8,16.5)])
		"down":
			line.call([Vector2(13,4),Vector2(13,14)],3.0)
			fill.call([Vector2(7.5,12),Vector2(18.5,12),Vector2(13,18.5)])
			line.call([Vector2(5,22),Vector2(21,22)],2.0)
		"cut":
			line.call([Vector2(7,5),Vector2(17,18)],2.2)
			line.call([Vector2(19,5),Vector2(9,18)],2.2)
			draw_arc(at+Vector2(7.6,19.6),2.5,0,TAU,12,ink,2.0,true)
			draw_arc(at+Vector2(18.4,19.6),2.5,0,TAU,12,ink,2.0,true)
		"talk":
			draw_rect(Rect2(at+Vector2(4,6),Vector2(18,11)),ink)
			fill.call([Vector2(8,16),Vector2(14,16),Vector2(8,22)])
			for x in [9,13,17]:
				draw_circle(at+Vector2(x,11.5),1.3,Color("#1c2224"))
		"coin":
			draw_arc(at+Vector2(13,13),8.0,0,TAU,20,ink,2.0,true)
			line.call([Vector2(16,9.8),Vector2(11,9.8),Vector2(10.5,12.5),Vector2(15.5,13.5),Vector2(15,16.4),Vector2(10,16.4)],1.6)
			line.call([Vector2(13,7),Vector2(13,19)],1.4)
		"wheel":
			draw_arc(at+Vector2(13,13),8.0,0,TAU,20,ink,2.6,true)
			draw_circle(at+Vector2(13,13),2.4,ink)
			line.call([Vector2(5.5,12),Vector2(20.5,12)],2.0)
			line.call([Vector2(13,13),Vector2(13,20.5)],2.0)
		"box":
			draw_rect(Rect2(at+Vector2(4.5,10),Vector2(17,11)),ink,false,2.0)
			fill.call([Vector2(4,10),Vector2(7,5),Vector2(19,5),Vector2(22,10)])
			draw_rect(Rect2(at+Vector2(11,13),Vector2(4,3.4)),ink)
		"lift":
			fill.call([Vector2(4.5,12),Vector2(12,12),Vector2(8.2,5)])
			fill.call([Vector2(14,14),Vector2(21.5,14),Vector2(17.8,21)])
		"seat":
			line.call([Vector2(7.5,4),Vector2(7.5,22)],2.6)
			line.call([Vector2(7.5,14),Vector2(18.5,14),Vector2(18.5,22)],2.6)
		"screen":
			draw_rect(Rect2(at+Vector2(4,5),Vector2(18,12)),ink,false,2.0)
			line.call([Vector2(13,17),Vector2(13,21)],2.0)
			line.call([Vector2(8,21.5),Vector2(18,21.5)],2.0)
		"note":
			draw_circle(at+Vector2(13,7),2.0,ink)
			line.call([Vector2(13,11),Vector2(13,21)],3.0)
