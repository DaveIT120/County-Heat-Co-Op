extends VBoxContainer
## Kontakte im Handy: alle besonderen Figuren. Wen man noch nicht getroffen hat, der steht als ????? da.
## Ein Tipp öffnet die Person mit Zuneigung, Geschenk, laufendem Auftrag und neuen Angeboten.

const Outfits := preload("res://outfit_catalog.gd")
const Gifts := preload("res://friend_rewards.gd")
const Stories := preload("res://county_stories.gd")
const Catalog := preload("res://weapon_catalog.gd")
const INK := Color("#eef7f3")
const MUTED := Color("#a5c1bb")
const MINT := Color("#a0eed0")
const GOLD := Color("#ffd23e")
const PINK := Color("#f08cc0")

var world: Node3D
var phone: Control
var person := ""
var _stamp := ""


func setup(host: Node3D, owner_phone: Control) -> void:
	world = host
	phone = owner_phone
	add_theme_constant_override("separation",7)


func open(id := "") -> void:
	person = id
	_stamp = ""
	if id!="" and world.quests.met(id):
		world.quests.request(&"open",id)
	refresh()


func refresh() -> void:
	var quests: Node3D = world.quests
	var book: RefCounted = quests.bonds()
	if not book:
		return
	var now := str([person,quests.active,quests.offers.get(person,[]),book.met.keys(),book.points,quests.tracked,world.clock.day_index(),[world.tipoff.state(),world.crime.bribe_price(multiplayer.get_unique_id()),world.market.account(multiplayer.get_unique_id()).money] if person=="" else {}])
	if now==_stamp:
		return
	_stamp = now
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if person=="":
		_all(quests,book)
	else:
		_one(quests,book)


## Farbiges Schild mit der Art der Quest
func _tag(parent: Control, kind: String) -> void:
	_text(parent,str(Stories.CLASSES[kind][0]).to_upper(),11,Color(Stories.CLASSES[kind][1]))


## Übersicht: welche Arten es gibt und was gerade ansteht
func _overview(quests: Node3D, book: RefCounted) -> void:
	var done: bool = world.heist!=null and bool(world.heist.export_progress().get("done",false))
	var gate: bool = world.gangs.clock_open()
	_tag(self,"main")
	var row := _row("★","Operation Uhrwerk","Geschafft. Kann wiederholt werden." if done else "Frag Vesper in der Underground Bar" if gate else "Erst das Gebiet am Zentralamt von der Bande säubern",Color(Stories.CLASSES.main[1]))
	row.pressed.connect(open.bind("vesper"))
	var side: Array = Stories.SIDE.keys().filter(func(id): return not book.stories.has(id))
	_text(self,"%s: %d offen  ·  %s: %d offen  ·  Ereignisse: ★ auf der Karte" % [Stories.CLASSES.side[0]+"s",side.size(),Stories.CLASSES.bond[0]+"s",Gifts.GIFTS.keys().filter(func(id): return quests.wants_bond(id)).size()],12,MUTED)
	var world_bar: Dictionary = world.world_xp.bar()
	_text(self,"Weltstufe %d%s" % [world_bar.level,"  ·  noch %d Welt-XP bis %s" % [world_bar.left,world_bar.next] if int(world_bar.left)>0 else "  ·  alles offen"],12,Color("#a8e08a"))


func _all(quests: Node3D, book: RefCounted) -> void:
	_police()
	_overview(quests,book)
	if not quests.active.is_empty():
		_text(self,"Laufende Aufträge  %d/%d" % [quests.active.size(),quests.MAX_ACTIVE],16,GOLD)
		for id in quests.active:
			var quest: Dictionary = quests.active[id]
			var row := _row("!",quest.title,"%s  ·  %s  ·  %s" % [Stories.CLASSES[quests.class_of(quest)][0],quests.person(id).name,quests.state_text(quest)],GOLD if not quest.ready else MINT)
			row.pressed.connect(open.bind(id))
	var ids: Array[String] = quests.everyone()
	var known: Array = ids.filter(func(id): return book.met.has(id))
	_text(self,"Bekannte Leute  %d/%d" % [known.size(),ids.size()],16,INK)
	for id in known:
		var who: Dictionary = quests.person(id)
		var level: int = book.level(id)
		var row := _row("?" if quests.has_offer(id) else "",who.name,"%s\n♥ %d  ·  %d/100%s" % [who.title,level,book.value(id)%100 if level<10 else 100,"  ·  Geschenk erhalten" if book.gifted.has(id) else ""],GOLD)
		row.pressed.connect(open.bind(id))
	for id in ids:
		if not book.met.has(id):
			var row := _row("","?????",quests.HINTS.get(quests.person(id).place,""),MUTED)
			row.disabled = true


## Die Polizei steht immer ganz oben: Sie holt Täter ab, egal in welchem Zustand.
func _police() -> void:
	_text(self,"Notruf",16,INK)
	var tip: Dictionary = world.tipoff.state()
	var row := _row("☎","Polizei",str(tip.text),Color("#7db8ff"))
	row.name = "Polizei"
	row.disabled = tip.blocked
	row.pressed.connect(func():
		world.tipoff.request_call()
		_stamp = "")
	var peer := multiplayer.get_unique_id()
	var cost: int = world.crime.bribe_price(peer)
	if cost>0:
		var bribe := _row("★","Fahndung verschwinden lassen · $%d" % cost,"„Für den richtigen Betrag habe ich hier nie eine Akte gesehen.“  Alle Sterne weg, sofort.",Color("#ffd23e"))
		bribe.name = "Bestechen"
		bribe.disabled = int(world.market.account(peer).money)<cost
		bribe.pressed.connect(func():
			world.crime.request_bribe()
			_stamp = "")


func _one(quests: Node3D, book: RefCounted) -> void:
	var who: Dictionary = quests.person(person)
	var back := _button(self,"‹  Alle Kontakte",func(): open())
	back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text(self,who.name,22,INK)
	_text(self,who.title,14,MUTED)
	_text(self,book.summary(person),14,PINK)
	var gift: StringName = Gifts.GIFTS.get(person,&"")
	if gift!=&"":
		var got: bool = book.gifted.has(person)
		_text(self,("Geschenk: %s" % Outfits.item(gift).name) if got else "Bei 100/100 hat %s eine persönliche Bitte. Belohnung: ein Geschenk, das es sonst nirgends gibt." % who.name,13,MINT if got else MUTED)
	var here: Vector2 = quests.whereabouts(person)
	if here.is_finite():
		_button(self,"Weg zeigen",func():
			world.waypoints.place(here,quests.active.has(person)))
	if quests.active.has(person):
		var quest: Dictionary = quests.active[person]
		_text(self,"Dein Auftrag",16,GOLD)
		var box := _card(quest)
		_text(box,quests.state_text(quest),14,MINT if quest.ready else GOLD)
		if quest.type=="steal" and not quest.ready:
			var bar := ProgressBar.new()
			bar.max_value = int(quest.share)
			bar.value = int(quest.progress)
			bar.show_percentage = false
			bar.custom_minimum_size.y = 10
			box.add_child(bar)
		var row := HFlowContainer.new()
		box.add_child(row)
		if quest.ready:
			_button(row,"Belohnung holen  +$%d" % int(quest.reward),func(): quests.request(&"turn_in",person))
		_button(row,"Spur setzen",func(): quests.track(person))
		_button(row,"Abbrechen",func(): quests.request(&"cancel",person))
		return
	var list: Array = quests.offers.get(person,[])
	_text(self,"Aufträge",16,GOLD)
	if list.is_empty():
		_text(self,"Schreibt gerade …",14,MUTED)
	for i in list.size():
		var box := _card(list[i])
		var take := _button(box,"Annehmen  ·  $%d  ·  %d XP" % [int(list[i].reward),int(list[i].xp)],func(): quests.request(&"accept",person,i))
		if quests.active.size()>=quests.MAX_ACTIVE:
			take.disabled = true
			take.text = "Erst einen anderen Auftrag beenden"


func _card(quest: Dictionary) -> VBoxContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel",phone._surface(Color("#213b41"),14,12))
	add_child(plate)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",5)
	plate.add_child(box)
	_tag(box,world.quests.class_of(quest))
	_text(box,"%s   %s" % [quest.title,"★".repeat(int(quest.stars))+"☆".repeat(3-int(quest.stars))],16,INK)
	_text(box,quest.text,13,MUTED)
	return box


func _row(sign: String, title: String, below: String, tint: Color) -> Button:
	var row := _button(self,"",func(): pass)
	row.custom_minimum_size.y = 64 if "\n" in below else 50
	var name_label := _text(row,title,16,INK if title!="?????" else MUTED)
	name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name_label.offset_left = 40
	name_label.offset_top = 5
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.clip_text = true
	var small := _text(row,below,12,MUTED)
	small.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	small.offset_left = 40
	small.offset_top = 26
	small.autowrap_mode = TextServer.AUTOWRAP_OFF
	small.clip_text = true
	if sign!="":
		var badge := _text(row,sign,24,tint)
		badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		badge.offset_left = 14
		badge.offset_top = 8
	return row


func _text(parent: Node, value: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phone._label_style(label,tint,size)
	parent.add_child(label)
	return label


func _button(parent: Node, title: String, callback: Callable) -> Button:
	var button: Button = phone._button(title,callback,36)
	parent.add_child(button)
	return button
