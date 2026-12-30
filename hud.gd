extends Control

const Bindings := preload("res://keybindings.gd")

const PANEL := Color("#12191eef")
const TEXT := Color("#f3f2e9")
const MUTED := Color("#acb9bb")
const ACCENT := Color("#ffc46b")
const HIT := Color("#ff655b")
const SLOT_NAMES := ["Primär", "Sekundär", "Wurfobjekt", "Nahkampf", "Fäuste", "Medizin"]
const HIT_DURATION := 1.1
const INCOMING_DURATION := 1.15

var health := 100
var protected_now := false:
	set(value):
		if value!=protected_now:
			protected_now = value
			queue_redraw()
var active_slot := 0
var item_names := PackedStringArray(["Leer", "Leer", "Leer", "Leer", "Bereit", "Leer"])
var magazine := PackedInt32Array([0, 0])
var infinite_ammo := false
var reserve := PackedInt32Array([0, 0])
var calibers := PackedStringArray(["", ""])
var throwables := 0
var hit_time := 0.0
var damage_amount := 0
var armor_blocked := 0
var vest_label := ""
var armor := 0:
	set(value):
		if value!=armor:
			armor = value
			queue_redraw()
var armor_full := 0
var hit_origin := Vector3.ZERO
var incoming_time := 0.0
var incoming_origin := Vector3.ZERO
var player: Node3D
var reticle_visible := false
var _optical_crosshair := false
## Bits: linkes, rechtes Bein, linker, rechter Arm gebrochen, linker Arm ab (player.gd).
var injuries := 0
var _scope_zoom := 0
var _throw_charge := -1.0
var _scope_only := false
var _marker_time := 0.0
var _marker_kind: StringName
var county_time := ""
var county_money := 200
var world_progress := {}
var county_xp := 0
var property_label := ""
var property_difficulty := ""
var county_visible := true
var raid_progress := -1.0
var business_status := {}
var business_objective := ""
var witness_cues: Array[Dictionary] = []
var heist_cues: Array[Dictionary] = []
var hearing_cues: Array[Node3D] = []
var _masked := false
var _wanted := 0
## Blauer Stern: Festnahme ohne Schusswaffen (county_traffic_stop.gd).
var _blue := 0
var _mask_meter := -1.0
var _air := -1.0
var _air_left := 0
var _air_tank := false
var _report_meter := -1.0
var _mask_available := false
const Loot := preload("res://weapon_catalog.gd")
var _pickup_toast: PanelContainer
var _pickup_icon: Control
var _pickup_label: Label
var _pickup_left := 0.0
var _live: Control
var _car_status: Control
var _escape := -1.0
var _escape_blink := false
var _in_dark := false
var _live_shown := false
@onready var _pen: CanvasItem = self


func crime_display(masked: bool, stars: int, progress: float, report: float) -> void:
	if _masked == masked and _wanted == stars and _mask_meter == progress and _report_meter == report:
		return
	_masked = masked
	_wanted = stars
	_mask_meter = progress
	_report_meter = report
	queue_redraw()


## Luft unter Wasser: Anteil (unter 0 = nichts zeigen) und Sekunden.
func set_air(share: float, seconds: int, tank := false) -> void:
	if (share<0.0)==(_air<0.0) and seconds==_air_left and tank==_air_tank and absf(share-_air)<0.004:
		return
	_air = share
	_air_left = seconds
	_air_tank = tank
	queue_redraw()


func set_blue_star(count: int) -> void:
	if count!=_blue:
		_blue = count
		queue_redraw()


## Leute, die die Spürnase durch Wände wittert (stims.gd)
var scent: Array[Node3D] = []
## Laufende Stims: [Name, Rest 0 bis 1, Farbe]
var _stims := []


func set_stims(rows: Array) -> void:
	if rows.is_empty() and _stims.is_empty():
		return
	_stims = rows
	queue_redraw()


func _draw_stims(at: Vector2) -> void:
	for i in _stims.size():
		var row: Array = _stims[i]
		var spot := at - Vector2(0, i * 24.0)
		_pen.draw_rect(Rect2(spot, Vector2(140, 21)), PANEL)
		_pen.draw_rect(Rect2(spot + Vector2(0, 18), Vector2(140.0 * float(row[1]), 3)), Color(row[2]))
		_label(spot + Vector2(8, 14), str(row[0]), 12, Color(row[2]), 124)


## Fortschritt beim Heilen, -1 = nichts. moving: Man darf dabei laufen.
var _care := -1.0
var _care_title := ""


func set_care(share: float, title: String, _moving := true) -> void:
	if share==_care:
		return
	_care = share
	_care_title = title
	_live.queue_redraw()


func _draw_care(center: Vector2) -> void:
	var plate := center + Vector2(-105, 62)
	_pen.draw_rect(Rect2(plate, Vector2(210, 34)), PANEL)
	_pen.draw_rect(Rect2(plate + Vector2(8, 23), Vector2(194, 6)), Color("#404b50"))
	_pen.draw_rect(Rect2(plate + Vector2(8, 23), Vector2(194.0 * clampf(_care, 0.0, 1.0), 6)), Color("#81dcaf"))
	_label(plate + Vector2(8, 16), _care_title, 13, TEXT, 150)
	_label(plate + Vector2(168, 16), "%d %%" % roundi(_care * 100.0), 13, MUTED, 40)


## Sekunden, bis die Suche ins Entkommen übergeht (-1 = nicht gesucht), sicher = gerade gesehen.
var _chase := -1.0
var _chase_hot := false


func set_chase(left: float, hot: bool) -> void:
	var next := ceilf(left) if left>=0.0 else -1.0
	if next==_chase and hot==_chase_hot:
		return
	_chase = next
	_chase_hot = hot
	_live.queue_redraw()


## Sekunden bis zum Entkommen (-1 = keine Flucht). Gezeichnet wird auf der schnellen Ebene.
func set_escape(left: float) -> void:
	var next := ceilf(left) if left>=0.0 else -1.0
	var blink := left>=0.0 and fposmod(left,0.7)<0.4
	if next==_escape and blink==_escape_blink:
		return
	_escape = next
	_escape_blink = blink
	_live.queue_redraw()


## Unsichtbar für alle ohne Lampe (county_lighting.gd).
func set_hidden_in_dark(active: bool) -> void:
	if active!=_in_dark:
		_in_dark = active
		queue_redraw()


func update_county(time: String, property_name: String, difficulty: String, show_county := true, mask_available := false) -> void:
	if time == county_time and property_name == property_label and difficulty == property_difficulty and county_visible == show_county and _mask_available == mask_available:
		return
	county_time = time
	property_label = property_name
	property_difficulty = difficulty
	county_visible = show_county
	_mask_available = mask_available
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_live = Control.new()
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_live)
	_live.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_live.draw.connect(_draw_live)
	# Jede Änderung an den Anzeigen (queue_redraw von außen) zieht die Ebene mit nach.
	draw.connect(_live.queue_redraw)
	_car_status = preload("res://car_status.gd").new()
	add_child(_car_status)
	_pickup_toast = PanelContainer.new()
	add_child(_pickup_toast)
	_pickup_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pickup_toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_pickup_toast.offset_left = 18
	_pickup_toast.offset_right = 316
	_pickup_toast.offset_top = -149
	_pickup_toast.offset_bottom = -103
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",10)
	_pickup_toast.add_child(row)
	_pickup_icon = preload("res://inventory_icon.gd").new()
	_pickup_icon.custom_minimum_size = Vector2(48,34)
	row.add_child(_pickup_icon)
	_pickup_label = Label.new()
	row.add_child(_pickup_label)
	_pickup_toast.hide()


func show_pickup(item: StringName, amount: int, gross: int) -> void:
	var spec := Loot.item(item)
	var rarity: int = spec.rarity
	var label: String = {"cash_bundle":"Geldbündel","gold_watch":"Golduhr","safe_key":"Tresorschlüssel","lockpick":"Dietrich"}.get(item,spec.name)
	_pickup_label.text = "+ %s%s  ·  %s%s" % [label," ×%d" % amount if amount>1 else "",
		Loot.RARITY_NAMES[rarity-1],"  ·  ca. $%d" % gross if gross>0 else ""]
	_pickup_label.modulate = Loot.rarity_color(rarity)
	_pickup_icon.item = item
	_pickup_icon.queue_redraw()
	_pickup_toast.modulate.a = 1.0
	_pickup_toast.show()
	_pickup_left = 2.7


func show_hit(amount: int, origin: Vector3, blocked := 0) -> void:
	damage_amount = amount
	armor_blocked = blocked
	hit_origin = origin
	hit_time = HIT_DURATION
	queue_redraw()


func show_incoming_fire(origin: Vector3) -> void:
	incoming_origin = origin
	incoming_time = INCOMING_DURATION
	_live.queue_redraw()


func set_aim_display(optical_crosshair: bool, magnification: int, scope_only := false) -> void:
	if optical_crosshair == _optical_crosshair and magnification == _scope_zoom and scope_only == _scope_only:
		return
	_optical_crosshair = optical_crosshair
	_scope_zoom = magnification
	_scope_only = scope_only
	queue_redraw()


var _charge_name := "WURFKRAFT"


func set_throw_charge(value: float, caption := "WURFKRAFT") -> void:
	if caption!=_charge_name:
		_charge_name = caption
		queue_redraw()
	if not is_equal_approx(value, _throw_charge):
		_throw_charge = value
		queue_redraw()


func confirm_hit(kind: StringName) -> void:
	_marker_kind = kind
	_marker_time = 0.52 if kind in [&"parry", &"parried", &"blocked"] else 0.34 if kind == &"headshot" else 0.23
	_live.queue_redraw()


func _process(delta: float) -> void:
	if is_instance_valid(player) and player.is_multiplayer_authority():
		var car: Node3D = player.vehicle if is_instance_valid(player.vehicle) and player.car_pose>0.5 else null
		_car_status.watch(car if car and car.get("wheel_entities")!=null and not car.is_in_group("player_helicopter") and not car.is_in_group("player_fighter") and not car.is_in_group("player_tank") else null)
	if _pickup_left>0.0:
		_pickup_left = maxf(0.0,_pickup_left-delta)
		_pickup_toast.modulate.a = minf(1.0,_pickup_left/0.35)
		if _pickup_left==0.0:
			_pickup_toast.hide()
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured != reticle_visible or hit_time > 0.0 or incoming_time > 0.0 or _marker_time > 0.0 or captured and not hearing_cues.is_empty():
		if captured != reticle_visible:
			reticle_visible = captured
			queue_redraw()
		hit_time = maxf(0.0, hit_time - delta)
		incoming_time = maxf(0.0, incoming_time - delta)
		_marker_time = maxf(0.0, _marker_time - delta)
		_live.queue_redraw()
		_live_shown = true
	elif _live_shown:
		# Ein letztes Mal, damit nichts Abgelaufenes stehen bleibt.
		_live_shown = false
		_live.queue_redraw()


func _label(pos: Vector2, value: String, pixels: int, color: Color, width := -1.0) -> void:
	_pen.draw_string(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, width, pixels, color)


## Lange Namen kleiner schreiben statt abschneiden (bis 10 Punkt).
var _fits := {}
func _fitting(value: String, pixels: int, width: float) -> int:
	if not _fits.has(value):
		if _fits.size()>200:
			_fits.clear()
		var wide := ThemeDB.fallback_font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
		_fits[value] = pixels if wide<=width else maxi(10,floori(pixels*width/wide))
	return _fits[value]


func _bearing(origin: Vector3) -> Vector2:
	var view := get_viewport().get_camera_3d()
	var forward := -view.global_basis.z if view else -player.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var offset := origin - player.global_position
	return Vector2(offset.dot(forward.cross(Vector3.UP)), -offset.dot(forward))


func _draw_incoming(center: Vector2) -> void:
	var bearing := _bearing(incoming_origin)
	if bearing.length_squared() < 0.001:
		return
	var angle := bearing.angle()
	var outward := bearing.normalized()
	var side := outward.orthogonal()
	var fade := minf(1.0, incoming_time * 2.8)
	_pen.draw_arc(center, 95, angle - 0.235, angle + 0.235, 22, Color(PANEL, fade), 9, true)
	_pen.draw_arc(center, 95, angle - 0.235, angle + 0.235, 22, Color(ACCENT, fade), 4, true)
	var arrow := PackedVector2Array([center + outward * 113, center + outward * 103 + side * 6, center + outward * 103 - side * 6])
	_pen.draw_colored_polygon(arrow, Color(ACCENT, fade))


func _draw_awareness(center: Vector2, scale_factor: float) -> void:
	var occupied := {}
	for marker in witness_cues+heist_cues:
		var direction := _bearing(marker.at).normalized()
		if direction.is_zero_approx():
			continue
		var angle := direction.angle()
		var sector := roundi(angle*5.0)
		var lane: int = occupied.get(sector,0)
		occupied[sector] = lane+1
		var distance := 132.0+lane*24.0
		var side := direction.orthogonal()
		var dot := center+direction*distance
		var value := clampf(float(marker.value),0.0,1.0)
		var ink := HIT if marker.calling else ACCENT.lerp(HIT,value)
		_pen.draw_colored_polygon(PackedVector2Array([dot+direction*9,dot-direction*2+side*6,dot-direction*2-side*6]),ink)
		var bar := dot-direction*8
		_pen.draw_line(bar-side*17,bar+side*17,PANEL,7,true)
		_pen.draw_line(bar-side*16,bar+side*(32.0*value-16.0),ink,3,true)
		if marker.calling:
			_label(dot-direction*22-Vector2(3,-4),"!",18,HIT)
		elif marker.get("camera",false):
			var lens := dot-direction*22
			_pen.draw_rect(Rect2(lens-Vector2(7,4),Vector2(11,8)),ink,false,1.4)
			_pen.draw_colored_polygon(PackedVector2Array([lens+Vector2(4,0),lens+Vector2(8,-4),lens+Vector2(8,4)]),ink)
	var camera := get_viewport().get_camera_3d()
	if camera:
		for actor in scent:
			if is_instance_valid(actor) and actor.health>0 and not camera.is_position_behind(actor.global_position):
				# Spürnase: Umriss durch die Wand.
				var foot := camera.unproject_position(actor.global_position)/scale_factor
				var head := camera.unproject_position(actor.global_position+Vector3.UP*1.75)/scale_factor
				var tall := maxf(6.0,foot.y-head.y)
				_pen.draw_rect(Rect2(Vector2(foot.x-tall*0.17,head.y),Vector2(tall*0.34,tall)),Color("#ff6a5a") if actor.get("uniform") else Color("#4ff0d0"),false,1.5)
		for actor in hearing_cues:
			if not is_instance_valid(actor) or actor.health<=0:
				continue
			var point: Vector3 = actor.investigation_marker()
			if camera.is_position_behind(point):
				continue
			var at := camera.unproject_position(point)/scale_factor
			_pen.draw_circle(at,10.5,PANEL)
			_label(at+Vector2(-4.2,5.7),"?",16,ACCENT)


## Alles, was sich im Gefecht jedes Bild ändert: Fadenkreuz, Treffer, Beschuss, Warnungen. Liegt auf
## einer eigenen Ebene, damit die rund 30 Texte der Anzeigen nicht jedes Mal mit neu entstehen.
func _draw_live() -> void:
	_pen = _live
	var scale_factor := clampf(minf(size.x / 800.0, size.y / 450.0), 0.4, 1.25)
	_pen.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_factor)
	var area := size / scale_factor
	var center := area * 0.5
	if reticle_visible and not _optical_crosshair:
		_pen.draw_circle(center, 3.0, PANEL)
		_pen.draw_circle(center, 1.6, TEXT)
	if _marker_time > 0.0:
		_draw_marker(center)
	if reticle_visible:
		_draw_awareness(center,scale_factor)
	if not _scope_only:
		_draw_hits(center, area)
	if _care>=0.0:
		_draw_care(center)
	if _chase>=0.0 and _escape<0.0 and county_visible and not _scope_only:
		var tag := Vector2(area.x/2-76.0,_alert_top()+31.0)
		_pen.draw_rect(Rect2(tag,Vector2(152,21)),PANEL)
		_pen.draw_string(ThemeDB.fallback_font,tag+Vector2(0,15),"VERFOLGUNG  %d:%02d" % [int(_chase)/60,int(_chase)%60],HORIZONTAL_ALIGNMENT_CENTER,152,13,Color("#ff5a3c") if _chase_hot else Color("#ffc46b"))
	if _escape>=0.0 and county_visible and not _scope_only:
		var plate := Vector2(area.x/2-76.0,_alert_top()+(31.0 if _masked or _wanted>0 or _blue>0 else 0.0))
		_pen.draw_rect(Rect2(plate,Vector2(152,21)),PANEL)
		_pen.draw_string(ThemeDB.fallback_font,plate+Vector2(0,15),"ENTKOMMEN  %d:%02d" % [int(_escape)/60,int(_escape)%60],HORIZONTAL_ALIGNMENT_CENTER,152,13,Color("#ff3b34") if _escape_blink else Color("#8a2622"))
	_pen = self


## Sterne und Flucht stehen unter dem Kompass und der Wegbeschreibung, nie darauf.
func _alert_top() -> float:
	var nav: Node3D = player.field_site.get_parent().waypoints if is_instance_valid(player) and player.field_site else null
	if not nav or not nav.marker.is_finite():
		return 10.0
	return 41.0 if nav.instruction.is_empty() else 68.0


## Beim Bauen stören Gesundheit, Waffen und Munition nur.
func _building() -> bool:
	return is_instance_valid(player) and player.is_multiplayer_authority() and player.field_site and player.field_site.get_parent().furniture.placing()


func _draw() -> void:
	_pen = self
	var scale_factor := clampf(minf(size.x / 800.0, size.y / 450.0), 0.4, 1.25)
	_pen.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_factor)
	var area := size / scale_factor
	var center := area * 0.5
	if reticle_visible and _scope_zoom > 0:
		var zoom_pos := Vector2(center.x + (12 if _scope_only else -24), area.y * 0.84 if _scope_only else area.y - 61)
		if not _scope_only:
			_pen.draw_rect(Rect2(zoom_pos, Vector2(48, 25)), PANEL)
		_pen.draw_string(ThemeDB.fallback_font, zoom_pos + Vector2(0, 18), "%d×" % _scope_zoom, HORIZONTAL_ALIGNMENT_CENTER, 48, 15, ACCENT)
	if _scope_only:
		return
	if county_visible and is_instance_valid(player) and player.field_site:
		_draw_compass(area)
	if county_visible and not county_time.is_empty():
		_pen.draw_rect(Rect2(Vector2(18,34),Vector2(120,26)), PANEL)
		_label(Vector2(28,52),county_time,14,ACCENT,107)
		_pen.draw_rect(Rect2(Vector2(143,34),Vector2(152,26)), PANEL)
		_label(Vector2(153,52),"$%d" % county_money,14,TEXT,81)
		# Level und wie weit es bis zum nächsten ist.
		_label(Vector2(242,52),"Lv %d" % (county_xp/120),14,ACCENT,50)
		_pen.draw_rect(Rect2(143,56,152,4),Color(1,1,1,0.13))
		_pen.draw_rect(Rect2(143,56,152.0*float(county_xp%120)/120.0,4),Color("#7fd4ff"))
		if not world_progress.is_empty():
			# Weltfortschritt, für alle Spieler gemeinsam: Stufe und was als Nächstes aufgeht.
			var nav: Node3D = player.field_site.get_parent().waypoints if is_instance_valid(player) and player.field_site else null
			# Mit Wegpunkt steht der Kompass in der Mitte: dann nur so breit, wie links davon Platz ist.
			var wide := minf(168.0,area.x*0.5-126.0-306.0) if nav and nav.marker.is_finite() else 168.0
			if _wanted>0 or _blue>0 or _masked:
				# Die Sterne stehen in der Mitte: bis dorthin, nicht darunter.
				wide = minf(wide,area.x*0.5-84.0-300.0)
			_pen.draw_rect(Rect2(Vector2(300,34),Vector2(wide,26)), PANEL)
			_label(Vector2(310,52),"Welt %d" % world_progress.level,14,Color("#a8e08a"),52)
			if wide>160.0:
				_label(Vector2(364,51),str(world_progress.next),11,MUTED,100)
			_pen.draw_rect(Rect2(300,56,wide,4),Color(1,1,1,0.13))
			_pen.draw_rect(Rect2(300,56,wide*float(world_progress.share),4),Color("#8fd46a"))
	if county_visible and not property_label.is_empty():
		_pen.draw_rect(Rect2(Vector2(18,65),Vector2(330,45)), PANEL)
		_label(Vector2(28,83),property_label,14,TEXT,280)
		var actions := "[%s] Beute" % Bindings.display_name(&"property_info")
		if _mask_available:
			actions += "  ·  [%s] Maske" % Bindings.display_name(&"toggle_mask")
		_label(Vector2(28,102),"%s  ·  %s" % [property_difficulty,actions],12,MUTED,311)
	elif county_visible and _masked and _mask_available:
		_label(Vector2(20,79),"[%s halten] Maske abziehen" % Bindings.display_name(&"toggle_mask"),13,ACCENT)
	if county_visible and (_masked or _wanted>0 or _blue>0):
		var line := Vector2(area.x/2-76.0,_alert_top())
		_pen.draw_rect(Rect2(line,Vector2(176 if _wanted>5 else 152,29)),PANEL)
		for i in 6 if _wanted>5 else 5:
			_label(line+Vector2(18+i*24,21),"★" if i<maxi(_wanted,_blue) else "☆",19,Color("#4d8dff") if i<_blue else ACCENT if i<_wanted else MUTED)
	if _building():
		return
	if _mask_meter >= 0.0:
		_action_meter(center+Vector2(-87,64),"Maske abnehmen" if _masked else "Maske aufsetzen",_mask_meter,ACCENT)
	if _air>=0.0:
		_action_meter(center+Vector2(-87,area.y*0.5-128),"%s · %d:%02d" % ["Flasche" if _air_tank else "Luft",_air_left/60,_air_left%60],_air,HIT if not _air_tank and _air_left<=9 or _air_tank and _air_left<=30 else Color("#7fd4ff"))
	if raid_progress>=0.0 and county_visible:
		_action_meter(Vector2(18,114),"Beute · %d %%" % floori(raid_progress*100.0),raid_progress,ACCENT)
	if _report_meter >= 0.0 and witness_cues.is_empty():
		_action_meter(center+Vector2(-87,97),"Notruf wird aufgebaut",_report_meter,HIT)
	if _throw_charge >= 0.0:
		var power_pos := center + Vector2(-60, 59)
		_pen.draw_rect(Rect2(power_pos, Vector2(120, 26)), PANEL)
		_pen.draw_string(ThemeDB.fallback_font, power_pos + Vector2(0, 14), _charge_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 11, TEXT)
		_pen.draw_rect(Rect2(power_pos + Vector2(4, 18), Vector2(112, 4)), MUTED)
		_pen.draw_rect(Rect2(power_pos + Vector2(4, 18), Vector2(112 * _throw_charge, 4)), ACCENT)
	var hp := Vector2(18, area.y - 78)
	if county_visible:
		var top := hp+Vector2(0,-6-(28 if _in_dark else 0)-(28 if not vest_label.is_empty() else 0))
		if not business_status.is_empty():
			top.y -= 86
			_pen.draw_rect(Rect2(top,Vector2(218,82)),PANEL)
			for i in 2:
				var amount: int = business_status.stock if i==0 else business_status.supplies
				var row := top+Vector2(12,19+i*37)
				_label(row,"WARE" if i==0 else "VORRÄTE",13,MUTED)
				_label(row+Vector2(145,0),"%d %%" % amount,13,TEXT)
				_pen.draw_rect(Rect2(row+Vector2(0,7),Vector2(194,7)),Color("#404b50"))
				_pen.draw_rect(Rect2(row+Vector2(0,7),Vector2(1.94*amount,7)),Color("#81dcaf") if i==0 else ACCENT)
		if business_objective!="":
			_pen.draw_rect(Rect2(top-Vector2(0,36),Vector2(448,32)),PANEL)
			_label(top+Vector2(12,-15),business_objective,14,ACCENT,424)
	if _in_dark:
		var shade := hp + Vector2(0, -28 if vest_label.is_empty() else -56)
		_pen.draw_rect(Rect2(shade, Vector2(174, 24)), PANEL)
		_label(shade + Vector2(12, 17), "Im Dunkeln verborgen", 13, Color("#9fb8ea"), 156)
	_pen.draw_rect(Rect2(hp, Vector2(174, 60)), PANEL)
	_label(hp + Vector2(12, 21), "UNVERWUNDBAR" if protected_now else "GESUNDHEIT", 12, Color("#f2c14e") if protected_now else MUTED)
	_label(hp + Vector2(125, 22), str(health), 18, TEXT)
	_pen.draw_rect(Rect2(hp + Vector2(12, 35), Vector2(150, 9)), Color("#404b50"))
	_pen.draw_rect(Rect2(hp + Vector2(12, 35), Vector2(1.5 * mini(health, 100), 9)), HIT if health <= 30 else Color("#81dcaf"))
	if injuries != 0:
		var names: Array[String] = []
		if injuries & 3:
			names.append("Beine gebrochen" if injuries & 3 == 3 else "Bein gebrochen")
		if injuries & 12:
			names.append("Arme gebr." if injuries & 12 == 12 else "Arm gebrochen" if names.is_empty() else "Arm")
		if injuries & 16:
			names.append("Arm ab")
		_label(hp + Vector2(12, 56), " · ".join(names), 10, HIT, 156)
	if health > 100:
		_pen.draw_rect(Rect2(hp + Vector2(12, 35), Vector2(3.0 * (health - 100), 9)), Color("#f2c14e"))
	if not vest_label.is_empty():
		_pen.draw_rect(Rect2(hp + Vector2(0, -28), Vector2(174, 24)), PANEL)
		_label(hp + Vector2(12, -13), vest_label, 13, Color("#8fc4ff"), 118)
		_label(hp + Vector2(134, -13), str(armor), 14, TEXT)
		_pen.draw_rect(Rect2(hp + Vector2(12, -9), Vector2(150, 3)), Color("#404b50"))
		if armor_full>0:
			_pen.draw_rect(Rect2(hp + Vector2(12, -9), Vector2(150.0*armor/armor_full, 3)), Color("#5aa8ff"))

	var slots := Vector2(area.x - 650, area.y - 78)
	for i in SLOT_NAMES.size():
		var pos := slots + Vector2(i * 106, 0)
		_pen.draw_rect(Rect2(pos, Vector2(102, 60)), PANEL)
		if i == active_slot:
			_pen.draw_rect(Rect2(pos, Vector2(102, 3)), ACCENT)
		_label(pos + Vector2(8, 24), SLOT_NAMES[i], 12, ACCENT if i == active_slot else MUTED,74)
		var shortcut := Bindings.display_name(Bindings.SLOT_ACTIONS[i] if i < 5 else &"use_medicine")
		if shortcut.length() <= 3:
			_label(pos + Vector2(84, 24), shortcut, 12, MUTED, 16)
		_label(pos + Vector2(8, 47), item_names[i], _fitting(item_names[i],15,88.0), TEXT, 90)
	var detail := "Wurfobjekte  × %d" % throwables
	if active_slot >= 3:
		detail = item_names[active_slot]
	if active_slot < 2:
		var title := calibers[active_slot] if not calibers[active_slot].is_empty() else "Munition"
		detail = "%s  ·  ∞" % title if infinite_ammo and not calibers[active_slot].is_empty() else "%s  ·  %d / %d" % [title, magazine[active_slot], reserve[active_slot]]
	_draw_stims(slots + Vector2(0, -31))
	_pen.draw_rect(Rect2(slots + Vector2(376, -31), Vector2(256, 28)), PANEL)
	_label(slots + Vector2(386, -11), detail, 15, TEXT, 238)


func _draw_hits(center: Vector2, area: Vector2) -> void:
	if incoming_time > 0.0:
		_draw_incoming(center)
	if hit_time <= 0.0:
		return
	var fade := minf(1.0, hit_time * 2.5)
	var bearing := _bearing(hit_origin)
	if bearing.length_squared() > 0.001:
		var angle := bearing.angle()
		_pen.draw_arc(center, 62, angle - 0.33, angle + 0.33, 22, Color(HIT, fade), 6, true)
	_pen.draw_rect(Rect2(Vector2.ZERO, area), Color(HIT, 0.22 * maxf(0, (hit_time - 0.75) / 0.35)))
	_label(center + Vector2(-16, 95), "−%d" % damage_amount, 20, Color(HIT, fade))
	if armor_blocked > 0:
		_label(center + Vector2(-58, 117), "Weste −%d Schaden" % armor_blocked, 14, Color(ACCENT, fade))


func _action_meter(at: Vector2, title: String, progress: float, tint: Color) -> void:
	_pen.draw_rect(Rect2(at,Vector2(174,27)),PANEL)
	_label(at+Vector2(9,15),title,12,TEXT,156)
	_pen.draw_rect(Rect2(at+Vector2(8,19),Vector2(158,4)),MUTED)
	_pen.draw_rect(Rect2(at+Vector2(8,19),Vector2(158*progress,4)),tint)


func _draw_compass(area: Vector2) -> void:
	var nav: Node3D = player.field_site.get_parent().waypoints
	if not nav.marker.is_finite():
		return
	var camera := get_viewport().get_camera_3d()
	var forward: Vector3 = -camera.global_basis.z if camera else -player.global_basis.z
	var axis := Vector2(forward.x,forward.z).normalized()
	var offset: Vector2 = nav.marker-Vector2(player.global_position.x,player.global_position.z)
	var heading := angle_difference(axis.angle(),nav.bearing.angle() if not nav.instruction.is_empty() else offset.angle())
	var center := Vector2(area.x*0.5,23)
	_pen.draw_rect(Rect2(center-Vector2(126,14),Vector2(252,29)),PANEL)
	for direction in [["N",-PI/2],["O",0.0],["S",PI/2],["W",PI]]:
		var angle := angle_difference(axis.angle(),float(direction[1]))
		if absf(angle)<1.17:
			_label(center+Vector2(angle*103.0-4,2),direction[0],11,MUTED)
	var pin := center+Vector2(clampf(heading*102,-114,114),7)
	var tint := Color("#61dbf1")
	_pen.draw_colored_polygon(PackedVector2Array([pin+Vector2(0,-5),pin+Vector2(5,0),pin+Vector2(0,5),pin+Vector2(-5,0)]),tint)
	if nav.instruction.is_empty():
		return
	_pen.draw_rect(Rect2(center+Vector2(-126,15),Vector2(252,27)),PANEL)
	var distance := "%.1f km" % (nav.remaining/1000.0) if nav.remaining>=1000 else "%d m" % roundi(nav.remaining)
	_label(center+Vector2(-114,34),nav.instruction,15,tint)
	_label(center+Vector2(57,34),distance,14,TEXT)
	if nav.autopilot:
		_pen.draw_rect(Rect2(center+Vector2(130,-14),Vector2(76,29)),PANEL)
		_label(center+Vector2(139,5),"Autopilot",12,tint)


func _draw_marker(center: Vector2) -> void:
	var label := ""
	var color := TEXT
	match _marker_kind:
		&"parry":
			label = "PARIERT"
			color = Color("#82e9f2")
		&"parried":
			label = "ABGEWEHRT"
			color = HIT
		&"blocked", &"guard":
			color = ACCENT
			if _marker_kind == &"blocked":
				label = "GEBLOCKT"
		&"headshot":
			color = Color("#ff2a2a")
	var fade := clampf(_marker_time * 7.0, 0.0, 1.0)
	var reach := 13.0 if _marker_kind == &"headshot" else 11.0
	var stroke := 3.0 if _marker_kind == &"headshot" else 2.0
	for direction in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_pen.draw_line(center + direction * 5, center + direction * reach, Color(PANEL, fade), stroke + 2.0, true)
		_pen.draw_line(center + direction * 5, center + direction * reach, Color(color, fade), stroke, true)
	if not label.is_empty():
		_pen.draw_string(ThemeDB.fallback_font, center + Vector2(-65, -22), label, HORIZONTAL_ALIGNMENT_CENTER, 130, 13, Color(color, fade))
