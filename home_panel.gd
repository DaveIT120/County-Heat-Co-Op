extends PanelContainer
## „Leute“: wer im eigenen Haus arbeitet, was er tun soll, wie er aussieht. Öffnet sich im Handy oder wenn man jemanden
## anspricht. Links die Mannschaft, rechts die ausgewählte Person oder die Liste zum Anheuern.

const Catalog := preload("res://weapon_catalog.gd")
const Editor := preload("res://look_editor.gd")
const Merchants := preload("res://merchants.gd")
const INK := Color("#eef7f3")
const MUTED := Color("#a5c1bb")
const GOLD := Color("#e8cf8f")
const RED := Color("#ff8f7a")

var world: Node3D
var staff: Node3D
var key := ""
var chosen := 0
var page := "man"
var _places := OptionButton.new()
var _names := VBoxContainer.new()
var _body := VBoxContainer.new()
var _money := Label.new()
var _stamp := ""
var _tick := 0.0
var editor: Control
var _editing := []


func setup(host: Node3D, interface: Node) -> void:
	world = host
	staff = host.staff
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#101a1ef7")
	plate.set_corner_radius_all(10)
	plate.set_content_margin_all(18)
	plate.border_color = Color("#3a5a55")
	plate.set_border_width_all(2)
	add_theme_stylebox_override("panel",plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",12)
	column.add_child(top)
	_text(top,"Leute",26,GOLD).autowrap_mode = TextServer.AUTOWRAP_OFF
	_places.focus_mode = FOCUS_NONE
	_places.size_flags_horizontal = SIZE_EXPAND_FILL
	_places.item_selected.connect(func(index): key = str(_places.get_item_metadata(index)); chosen = 0; page = "man"; refresh(true))
	top.add_child(_places)
	_money.add_theme_color_override("font_color",INK)
	top.add_child(_money)
	_button(top,"×",func(): world._show_panel(null)).custom_minimum_size.x = 40
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",16)
	column.add_child(row)
	var left := ScrollContainer.new()
	left.custom_minimum_size.x = 290
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(left)
	_names.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_child(_names)
	var right := ScrollContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(right)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation",8)
	right.add_child(_body)
	editor = Editor.new()
	interface.add_child(editor)
	editor.saved.connect(_dressed)
	editor.closed.connect(func(): _editing = [])
	visibility_changed.connect(func():
		if not visible and editor.visible:
			editor.hide()
			_editing = [])
	hide()


func open(house := "", man := 0) -> void:
	var mine: Array = staff.homes(multiplayer.get_unique_id())
	if house!="":
		key = house
	elif key not in mine:
		var here: String = world.furniture.home_for(multiplayer.get_unique_id())
		key = here if here!="" else str(mine[0]) if not mine.is_empty() else ""
	chosen = man
	page = "man" if man!=0 or not staff.of(key).is_empty() else "hire"
	var view := get_viewport().get_visible_rect().size
	size = Vector2(minf(1120,view.x-40),minf(720,view.y-40))
	position = (view-size)*0.5
	refresh(true)


func _process(delta: float) -> void:
	if not visible or editor.visible:
		return
	_tick -= delta
	if _tick<=0.0:
		_tick = 0.5
		refresh()


func refresh(force := false) -> void:
	var peer := multiplayer.get_unique_id()
	var crew: Array = staff.of(key)
	var money: int = world.market.account(peer).money
	var raid: Dictionary = world.raids.active.get(key,{})
	var stamp := str([key,chosen,page,crew.map(func(man): return [man.id,man.name,man.mode,man.gun,man.points.size(),man.get("cops",false),staff.state_of(man),man.skill]),money,raid.get("alarm"),raid.get("police")])
	if stamp==_stamp and not force:
		return
	_stamp = stamp
	_money.text = "$%d" % money
	var mine: Array = staff.homes(peer)
	_places.clear()
	for house in mine:
		_places.add_item(staff.label_of(house))
		_places.set_item_metadata(_places.item_count-1,house)
		if house==key:
			_places.select(_places.item_count-1)
	for box in [_names,_body]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	if mine.is_empty():
		_text(_body,"Du brauchst zuerst ein eigenes Haus oder Grundstück. Im Handy unter „Estates“ gibt es welche.",17,MUTED)
		return
	if not raid.is_empty() and raid.get("alarm",false):
		_text(_names,"EINBRUCH" if raid.kind=="thief" else "ÜBERFALL",20,RED)
		if world.raids.can_call(peer,key):
			_button(_names,"Polizei rufen",func(): world.raids.call_police(key))
		elif raid.get("police",0.0):
			_text(_names,"Polizei ist unterwegs",15,MUTED)
	_button(_names,"+ Jemanden anheuern",func(): page = "hire"; refresh(true),page=="hire")
	_button(_names,"Sicherheitstechnik",func(): page = "tech"; refresh(true),page=="tech")
	if chosen==0 and not crew.is_empty() and page=="man":
		chosen = int(crew[0].id)
	for man: Dictionary in crew:
		var button := _button(_names,"%s\n%s · %s" % [man.name,_role(man),staff.state_of(man)],func(): chosen = int(man.id); page = "man"; refresh(true),page=="man" and chosen==int(man.id))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
	match page:
		"hire": _hire(peer,money)
		"tech": _tech()
		_:
			var man: Dictionary = staff.find(key,chosen)
			if man.is_empty():
				page = "hire"
				_hire(peer,money)
			else:
				_man(peer,man,money)


func _role(man: Dictionary) -> String:
	return preload("res://looks.gd").ROBOTS[man.model].get_slice(" ",0) if man.role=="robot" else staff.ROLES[man.role].name


func _hire(peer: int, money: int) -> void:
	for role: String in ["guard","bodyguard","worker","mercenary"]:
		var row: Dictionary = staff.ROLES[role]
		_offer(row.name,"%s\n$%d pro Tag" % [row.text,row.wage],int(row.price),money,{"role":role})
	_text(_body,"Roboter",20,GOLD)
	for model: String in staff.ROBOTS:
		var row: Dictionary = staff.ROBOTS[model]
		_offer(preload("res://looks.gd").ROBOTS[model],{"r_diener":"Kocht, putzt und repariert deine Technik.","r_wache":"Läuft Streife, wird nie müde.","r_panzer":"Dick gepanzert. Bitte nicht im Porzellanzimmer."}[model]+"\n%d Leben, $%d Strom pro Tag" % [row.life,staff.ROLES.robot.wage],int(row.price),money,{"role":"robot","model":model})
	_text(_body,"Auftraggeber einziehen lassen",20,GOLD)
	_text(_body,"Wen du schon getroffen hast, kannst du zu dir holen. Du bekommst seine Aufträge dann zu Hause.",15,MUTED)
	var any := false
	for id: StringName in Merchants.PEOPLE:
		if world.quests.met(str(id)) and staff.lives_at(str(id))=="":
			any = true
			_offer(Merchants.person(id).name,str(Merchants.person(id).title),staff.resident_price(str(id)),money,{"role":"resident","model":str(id),"met":true})
	if not any:
		_text(_body,"Noch niemand dabei. Sprich unterwegs mit Händlern und Auftraggebern.",15,MUTED)


func _offer(title: String, text: String, price: int, money: int, data: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	_body.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(words)
	_text(words,title,18,INK)
	_text(words,text,14,MUTED)
	var buy := _button(row,"$%d" % price,func(): staff.ask("hire",key,0,data); page = "man"; chosen = 0)
	buy.custom_minimum_size.x = 120
	buy.disabled = money<price


func _tech() -> void:
	var count := {}
	for entry in world.home_tech.owned(key):
		count[entry.item] = int(count.get(entry.item,0))+1
	_text(_body,"Bestellen: Handy → Shop → „Sicherheit“. Danach im Baumodus aufstellen.",15,MUTED)
	for item: String in world.home_tech.KINDS:
		var row: Array = world.furniture.STOCK[item]
		_text(_body,"%s%s · $%d" % [row[0]," ×%d" % count[item] if count.has(item) else "",row[1]],17,GOLD if count.has(item) else INK)
		_text(_body,world.home_tech.HINTS[item],14,MUTED)


func _man(peer: int, man: Dictionary, money: int) -> void:
	var id := int(man.id)
	_text(_body,man.name,24,GOLD)
	var robot: bool = man.role=="robot"
	var wage := int(staff.ROLES[man.role].wage)
	_text(_body,"%s · %d Leben%s%s" % [_role(man),staff.life_of(man)," · Können %d %%" % roundi(float(man.skill)*100) if man.role!="resident" else ""," · $%d pro Tag" % wage if wage>0 else ""],15,MUTED)
	_text(_body,staff.state_of(man),17,INK)
	if float(man.get("out",0.0))>world.clock.seconds():
		var bill: int = staff.heal_price(man)
		_button(_body,"%s · $%d" % ["Kaution zahlen" if man.get("jail",false) else "Sofort reparieren" if robot else "Beste Ärzte bezahlen",bill],func(): staff.ask("heal",key,id)).disabled = money<bill
	var row := _row()
	_button(row,"Aussehen",_edit.bind(man))
	_button(row,"Platz festlegen" if man.role=="resident" else "Runde festlegen",func(): staff.start_marking(key,id); world._show_panel(null))
	_button(row,"Entlassen" if man.role!="resident" else "Ausziehen lassen",func(): _confirm_fire(man))
	if man.role!="resident":
		_text(_body,"Was soll er tun?" if not robot else "Betriebsart",18,GOLD)
		var modes := _row()
		for mode: String in staff.MODES:
			_button(modes,{"patrol":"Streife laufen","stand":"Posten halten","follow":"Mir folgen"}[mode],func(): staff.ask("mode",key,id,{"mode":mode}),man.mode==mode)
		_text(_body,"%d Punkte gesetzt. Ohne Punkte läuft er durchs ganze Haus." % man.points.size(),14,MUTED)
		if man.mode=="follow" and staff.fights(man):
			_button(_body,"Schießt auch auf Polizei: %s" % ("ja" if man.get("cops",false) else "nein"),func(): staff.ask("cops",key,id))
	if man.role=="mercenary" and man.get("hit",{}).is_empty() and float(man.get("out",0.0))<=world.clock.seconds():
		_text(_body,"Aufträge",18,GOLD)
		_text(_body,"Geht es schief, wird er verletzt, verhaftet oder getötet. Manchmal kommt die andere Seite danach zu dir nach Hause.",14,MUTED)
		for kind: String in staff.HITS:
			var hit: Dictionary = staff.HITS[kind]
			if kind!="boss":
				_job(man,kind,"%s · %s" % [hit.name,hit.text],-1,money)
		var here: CharacterBody3D = world.players.get_node_or_null(str(peer))
		var areas := []
		for i in world.gangs.areas.size():
			var area: Dictionary = world.gangs.areas[i]
			if area.phase=="held" and area.kind=="gang":
				areas.append([Vector2(area.center).distance_to(Vector2(here.global_position.x,here.global_position.z)) if here else 0.0,i])
		areas.sort_custom(func(a,b): return a[0]<b[0])
		for entry in areas.slice(0,6):
			var area: Dictionary = world.gangs.areas[entry[1]]
			_job(man,"boss","%s ausschalten · %s, %s" % [area.boss.name,area.title,area.name],entry[1],money)
	if man.role!="resident" and not (man.role=="worker"):
		_text(_body,"Waffe: %s" % (Catalog.item(man.gun).name if man.gun!=&"" else "keine"),18,GOLD)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation",6)
		flow.add_theme_constant_override("v_separation",6)
		_body.add_child(flow)
		var list: Array = staff.guns()
		list.sort_custom(func(a,b): return world.market.price(a)<world.market.price(b))
		for gun: StringName in list:
			var lock: String = world.furniture.blocked(peer,"ware:"+str(gun))
			var button := _button(flow,"%s · %s" % [Catalog.item(gun).name,lock if lock!="" else "$%d" % world.market.price(gun)],func(): staff.ask("gun",key,id,{"gun":gun}),man.gun==gun)
			button.disabled = lock!="" or money<world.market.price(gun) or man.gun==gun


func _job(man: Dictionary, kind: String, text: String, area: int, money: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	_body.add_child(row)
	var label := _text(row,"%s\nChance %d %%" % [text,roundi(staff.hit_odds(man,kind)*100.0)],14,INK)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	var send := _button(row,"Losschicken · $%d" % staff.HITS[kind].cost,func(): staff.ask("hit",key,int(man.id),{"kind":kind,"area":area}))
	send.disabled = money<int(staff.HITS[kind].cost)


func _confirm_fire(man: Dictionary) -> void:
	for child in _body.get_children():
		child.queue_free()
	_text(_body,"%s wirklich wegschicken? Das Geld gibt es nicht zurück." % man.name,18,INK)
	var row := _row()
	_button(row,"Ja, geh",func(): staff.ask("fire",key,int(man.id)); chosen = 0; refresh(true))
	_button(row,"Doch nicht",func(): refresh(true))


func _edit(man: Dictionary) -> void:
	_editing = [key,int(man.id)]
	editor.fixed = str(man.model) if man.role in ["robot","resident"] else ""
	var look: Dictionary = man.look
	if man.role=="resident" and not look.has("sets"):
		var who: Dictionary = Merchants.person(StringName(man.model))
		look = look.duplicate(true)
		look.sets = [man.model]
		look.tints = {"skin":who.get("skin","#d8ab8a"),"hair":who.get("hair","#2a2018"),"eyes":who.get("eyes","#5a7a8a"),"gang":"#7a1f2a","dark":"#2a1014"}
	editor.open("%s gestalten" % man.name,man.name,look,true,man.outfit,man.dyes)


func _dressed(result: Dictionary) -> void:
	if not _editing.is_empty():
		staff.ask("look",_editing[0],_editing[1],result)
	_editing = []
	editor.hide()
	refresh(true)


func _row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",8)
	row.add_theme_constant_override("v_separation",8)
	_body.add_child(row)
	return row


func _text(parent: Node, text: String, tall: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",tall)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable, on := false) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 36
	if on:
		button.add_theme_color_override("font_color",GOLD)
		button.add_theme_stylebox_override("normal",Editor._plate(Color("#3b4a3f")))
	button.pressed.connect(action)
	parent.add_child(button)
	return button
