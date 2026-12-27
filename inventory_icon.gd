extends Control

const Catalog := preload("res://weapon_catalog.gd")
const Outfits := preload("res://outfit_catalog.gd")
const VehicleParts := preload("res://vehicle_parts.gd")
const Pictures := preload("res://item_pictures.gd")
const INK := Color("#252e32")
const STEEL := Color("#9eb2b4")
const DARK := Color("#697f82")
const BRASS := Color("#dbb773")

var item: StringName


func _ready() -> void:
	if size == Vector2.ZERO and get_parent() is Container:
		custom_minimum_size = Vector2(49, 32)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pictures: Node = Pictures.instance(get_tree())
	pictures.ready_for.connect(func(id: StringName):
		if id==item:
			queue_redraw())


func _draw() -> void:
	var room := size.max(Vector2(47, 32))
	var picture: Texture2D = Pictures.instance(get_tree()).picture(item)
	if picture:
		var full := picture.get_size()
		var fit := full*minf(room.x/full.x, room.y/full.y)
		draw_texture_rect(picture, Rect2((room-fit)*0.5, fit), false)
		return
	if item==&"":
		return
	# Bis das Bild fertig ist: gezeichnetes Zeichen.
	draw_set_transform((room-Vector2(47, 32))*0.5)
	draw_rect(Rect2(1, 2, 45, 28), Color("#1a272a"))
	if Catalog.WEAPONS.has(item):
		_gun(Catalog.weapon(item).style)
	elif Catalog.AMMO.has(item):
		_ammo()
	elif Catalog.Valuables.ITEMS.has(item):
		match item:
			&"safe_key":
				draw_circle(Vector2(15,16),5,BRASS)
				draw_line(Vector2(18,16),Vector2(34,16),BRASS,3)
				draw_line(Vector2(32,16),Vector2(32,21),BRASS,3)
			&"cash_bundle":
				draw_rect(Rect2(10,10,26,13),Color("#78a479"))
				draw_rect(Rect2(21,10,5,13),Color("#e4d7ae"))
			&"painting", &"small_painting":
				draw_rect(Rect2(8,6,31,21),BRASS)
				draw_rect(Rect2(10,8,27,17),Color("#79a4ac"))
				draw_rect(Rect2(10,19,27,6),Color("#446a60"))
			&"briefcase":
				draw_rect(Rect2(17,7,13,6),BRASS,false,2)
				draw_rect(Rect2(8,12,31,14),Color("#875f45"))
			&"gold_watch":
				draw_rect(Rect2(19,5,9,23),DARK)
				draw_circle(Vector2(23,16),8,BRASS)
				draw_line(Vector2(23,10),Vector2(23,17),INK,2)
			_:
				var spec := Catalog.item(item)
				var colors := [STEEL, Color("#77b58a"), Color("#78aad5"), Color("#bd90d9"), BRASS]
				var tint: Color = colors[clampi(int(spec.rarity)-1,0,4)]
				var name_parts := str(spec.name).replace("-", " ").split(" ", false)
				var initials := name_parts[0].left(3).to_upper()
				if name_parts.size()>1 and not name_parts[1].begins_with("("):
					initials = (name_parts[0].left(1)+name_parts[1].left(1)).to_upper()
				draw_rect(Rect2(5,5,37,22),tint,false,1)
				draw_string(ThemeDB.fallback_font,Vector2(5,21),initials,HORIZONTAL_ALIGNMENT_CENTER,37,13,tint)
	elif VehicleParts.is_part(item):
		_vehicle_part()
	else:
		match Outfits.item(item).get("slot"):
			&"shirt": _shirt(Color("#53ad99"))
			&"vest": _shirt(Color(Outfits.item(item).color).lightened(0.35))
			&"gloves":
				var tint := Color(Outfits.item(item).color).lightened(0.18)
				for x in [9,26]:
					draw_rect(Rect2(x,13,12,9),tint)
					for finger in 4:
						draw_rect(Rect2(x+finger*3,6,2.4,8),tint)
					draw_rect(Rect2(x+2,23,9,4),tint.darkened(0.35))
				draw_line(Vector2(22,18),Vector2(24.5,13),tint,3)
				draw_line(Vector2(25,18),Vector2(22.5,13),tint,3)
			&"headwear":
				# Zylinder: Krempe, hoher Kopf, rotes Band.
				draw_rect(Rect2(10, 22, 27, 4), Color("#151417"))
				draw_rect(Rect2(15, 6, 17, 17), Color("#1f1d22"))
				draw_rect(Rect2(15, 18, 17, 3), Color("#8f1426"))
				draw_line(Vector2(16, 7), Vector2(16, 17), Color("#3a3640"), 1.0)
			&"watch":
				var case_tint := Color(Outfits.item(item).color)
				draw_rect(Rect2(19,2,9,28),case_tint.darkened(0.35))
				draw_circle(Vector2(23.5,16),9,case_tint)
				draw_circle(Vector2(23.5,16),6.4,Color(Outfits.item(item).dial))
				draw_line(Vector2(23.5,16),Vector2(23.5,11.5),INK,1.4)
				draw_line(Vector2(23.5,16),Vector2(27,17),INK,1.4)
			&"pants":
				var leg := Color(Outfits.item(item).color).lightened(0.18)
				draw_rect(Rect2(14,4,19,7),leg)
				draw_rect(Rect2(14,11,8,17),leg)
				draw_rect(Rect2(25,11,8,17),leg)
			&"shoes":
				var shoe := Color(Outfits.item(item).color).lightened(0.15)
				for y in [6,18]:
					draw_rect(Rect2(10,y,10,8),shoe)
					draw_rect(Rect2(18,y+3,18,5),shoe)
					draw_rect(Rect2(10,y+8,27,2),Color(Outfits.item(item).sole))
			&"eyewear":
				draw_rect(Rect2(9, 12, 12, 8), DARK)
				draw_rect(Rect2(26, 12, 12, 8), DARK)
				draw_line(Vector2(20, 14), Vector2(27, 14), STEEL, 2.0)
			_:
				if Catalog.THROWN.has(item):
					draw_circle(Vector2(23, 18), 7, DARK)
					draw_rect(Rect2(21, 8, 6, 5), STEEL)
				else:
					draw_rect(Rect2(11, 12, 25, 9), DARK)
					draw_rect(Rect2(13, 9, 21, 4), STEEL)


func _vehicle_part() -> void:
	match VehicleParts.base_id(item):
		&"tires":
			draw_circle(Vector2(24, 16), 10, DARK)
			draw_arc(Vector2(24, 16), 9, 0, TAU, 18, STEEL, 2)
			draw_circle(Vector2(24, 16), 4, STEEL)
		&"fuel_can":
			draw_rect(Rect2(14, 10, 22, 16), Color("#b66255"))
			draw_rect(Rect2(20, 6, 12, 4), BRASS, false, 2)
			draw_line(Vector2(19, 13), Vector2(31, 23), INK, 2)
		&"engine_block":
			draw_rect(Rect2(8, 11, 29, 13), DARK)
			for index in range(3):
				draw_rect(Rect2(11 + index * 8, 8, 5, 10), STEEL)
		&"windshield",&"windows":
			draw_colored_polygon(PackedVector2Array([Vector2(13,8),Vector2(34,8),Vector2(40,24),Vector2(7,24)]),Color(0.62,0.83,0.9,0.75))
			draw_line(Vector2(17,20),Vector2(24,11),Color.WHITE,2.0)
		&"fuel_line":
			draw_polyline(PackedVector2Array([Vector2(7, 23), Vector2(16, 23), Vector2(16, 11), Vector2(38, 11)]), STEEL, 4)
		&"drive_belt":
			draw_arc(Vector2(23, 16), 9, 0, TAU, 15, DARK, 4)
		&"spark_plug":
			draw_line(Vector2(14, 23), Vector2(34, 9), STEEL, 5)
			draw_line(Vector2(19, 20), Vector2(26, 15), Color("#e8e3d2"), 7)
		_:
			draw_circle(Vector2(17, 15), 6, STEEL)
			draw_circle(Vector2(17, 15), 2.5, INK)
			draw_line(Vector2(23, 23), Vector2(35, 10), DARK, 4)


func _gun(style: StringName) -> void:
	if style in [&"pistol", &"revolver"]:
		draw_rect(Rect2(10, 9, 21, 6), STEEL)
		draw_colored_polygon(PackedVector2Array([Vector2(12, 14), Vector2(23, 14), Vector2(19, 25), Vector2(12, 25)]), DARK)
		if style == &"revolver":
			draw_rect(Rect2(30, 10, 7, 3), STEEL)
			draw_circle(Vector2(23, 15), 4, DARK)
		else:
			draw_rect(Rect2(21, 16, 5, 1.5), STEEL)
		return
	var compact := style in [&"smg", &"bullpup"]
	draw_rect(Rect2(7, 12, 30 if compact else 32, 5), STEEL)
	draw_rect(Rect2(5, 14, 11, 5), DARK)
	draw_rect(Rect2(19, 16, 4, 7), DARK)
	draw_rect(Rect2(36, 12, 6, 2.5), STEEL)
	if style in [&"smg", &"bullpup", &"carbine", &"rifle", &"belt", &"mounted"]:
		draw_rect(Rect2(25 if style != &"bullpup" else 12, 16, 6, 7), DARK)
	if style in [&"bolt", &"lever"]:
		draw_rect(Rect2(18, 8, 11, 3), DARK)
	if style in [&"belt", &"mounted"]:
		draw_line(Vector2(29, 17), Vector2(34, 24), DARK, 2.5)


func _ammo() -> void:
	var shell := item == &"ammo_12g"
	var rifle := item not in [&"rounds", &"ammo_45acp", &"ammo_357", &"ammo_45colt", &"ammo_57", &"ammo_12g"]
	var color := Color("#be5947") if shell else BRASS
	draw_rect(Rect2(8, 16, 31, 8), DARK)
	for index in range(3):
		var x := 13.0 + index * 10
		var top := 7.0 if rifle else 11.0
		draw_rect(Rect2(x - 2, top + 2, 4, 15 - top), color)
		if not shell:
			draw_colored_polygon(PackedVector2Array([Vector2(x - 2, top + 3), Vector2(x, top - 1), Vector2(x + 2, top + 3)]), BRASS.lightened(0.25))
		draw_rect(Rect2(x - 2, 16, 4, 2), BRASS)
	draw_line(Vector2(9, 23), Vector2(38, 23), INK, 1.0)


func _shirt(color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(15, 8), Vector2(20, 7), Vector2(23, 10), Vector2(27, 7), Vector2(32, 8),
		Vector2(38, 14), Vector2(32, 17), Vector2(30, 14), Vector2(30, 25), Vector2(16, 25),
		Vector2(16, 14), Vector2(13, 17), Vector2(8, 14),
	]), color)
