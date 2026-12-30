extends Node3D
## Getränke bei Vesper: Karte, Trink-Cinematic im Stil der übrigen Cinematics (schwarze Balken oben
## und unten, Untertitel im unteren Balken) und Rauschzustand des lokalen Spielers.

const C := preload("res://underground_bar_config.gd")
const P := preload("res://prop_mesh.gd")
const Sounds := preload("res://field_audio.gd")

const MENU := [
	{"id": &"bar_drink_cherry", "name": "Höllenkirsch", "price": 20, "strength": 0.22, "color": "#b3192f", "glass": "tumbler",
		"text": "Süß, scharf und ein bisschen gemein. Das Haus-Getränk."},
	{"id": &"bar_drink_shot", "name": "Schwefel-Shot", "price": 15, "strength": 0.30, "color": "#c9d23a", "glass": "shot",
		"text": "Ein Schluck, ein Funke. Nichts für Zögerliche."},
	{"id": &"bar_drink_wine", "name": "Mitternachtswein", "price": 35, "strength": 0.18, "color": "#4a0f2a", "glass": "wine",
		"text": "Dunkel wie der Keller, schwer wie ein Versprechen."},
	{"id": &"bar_drink_whisky", "name": "Rauchiger Whisky", "price": 45, "strength": 0.28, "color": "#b0702a", "glass": "tumbler",
		"text": "Dreihundert Jahre im Fass. Oder drei Wochen. Wer zählt schon."},
	{"id": &"bar_drink_milk", "name": "Teufelsmilch", "price": 10, "strength": 0.08, "color": "#efe3cf", "glass": "tall",
		"text": "Milch mit einem Schuss Zimtfeuer. Für sanfte Seelen."},
	{"id": &"bar_drink_water", "name": "Glas Wasser", "price": 0, "strength": -0.30, "color": "#a8d0e0", "glass": "tall",
		"text": "Klares Wasser. Macht den Kopf wieder leichter."},
]
const SERVE_LINES := {
	&"bar_drink_cherry": "Höllenkirsch. Langsam trinken, er beißt zurück.",
	&"bar_drink_shot": "Auf ex. Und dann nicht husten, das ist unhöflich.",
	&"bar_drink_wine": "Ein Glas Mitternacht. Genieß es.",
	&"bar_drink_whisky": "Rauchig, alt, teuer. Wie ich.",
	&"bar_drink_milk": "Teufelsmilch. Ich verurteile niemanden. Fast niemanden.",
	&"bar_drink_water": "Wasser. Vernünftig. Langweilig, aber vernünftig.",
}
const DURATION := 6.4
const SLIDE_END := 1.8
const DRINK_END := 5.0
const COUNTER_SPOT := Vector3(0.0, 0.0, -2.12)
const DECAY := 0.0055

var cast: Node3D
var world: Node3D
var level := 0.0
var _player: Node3D
var _drink: Dictionary = {}
var _elapsed := DURATION
var _camera := Camera3D.new()
var _glass: Node3D
var _layer := CanvasLayer.new()
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _fade := ColorRect.new()
var _caption := Label.new()
var _bars := 0.0
var _haze := ColorRect.new()
var _haze_material := ShaderMaterial.new()
var _time := 0.0
var _blackout := -1.0
var _stage := 0
var _lit: Dictionary = {}


func setup(owner_cast: Node3D, host: Node3D) -> void:
	cast = owner_cast
	world = host
	name = "Getränke"
	add_child(_camera)
	_camera.fov = 52.0
	_camera.near = C.NEAR
	_camera.environment = world.bar._environment
	_layer.layer = 4
	add_child(_layer)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float amount = 0.0;
uniform float time = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y * 9.0 + time * 1.7) * 0.006 * amount;
	uv.y += cos(uv.x * 7.0 + time * 1.3) * 0.004 * amount;
	vec2 split = vec2(0.012 * amount * (0.6 + 0.4 * sin(time * 0.9)), 0.0);
	vec3 base = texture(screen, uv).rgb;
	vec3 ghost = texture(screen, uv + split).rgb;
	vec3 colour = mix(base, ghost, 0.42 * clamp(amount, 0.0, 1.0));
	float vignette = smoothstep(0.85, 0.25, distance(SCREEN_UV, vec2(0.5)));
	colour *= mix(1.0, vignette, 0.55 * amount);
	colour = mix(colour, colour * vec3(1.08, 0.94, 0.96), 0.3 * amount);
	COLOR = vec4(colour, 1.0);
}
"""
	_haze_material.shader = shader
	_haze.material = _haze_material
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_haze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_haze.hide()
	var haze_layer := CanvasLayer.new()
	haze_layer.layer = 2
	add_child(haze_layer)
	haze_layer.add_child(_haze)
	for rect in [_top, _bottom, _fade]:
		rect.color = Color.BLACK
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(rect)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 19)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_caption)
	_layer.hide()
	process_priority = 100


static func entry(id: StringName) -> Dictionary:
	for drink in MENU:
		if drink.id==id:
			return drink
	return {}


## Glas mit Getränk, auch als Requisite in der Hand (activity_prop.gd ruft das für bar_drink_* auf).
static func build_glass(root: Node3D, id: StringName) -> void:
	var drink := entry(id)
	if drink.is_empty():
		return
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.82, 0.88, 0.92, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	var liquid := P.material(drink.color, 0.1, 0.3)
	match str(drink.glass):
		"shot":
			P.cylinder(root, 0.022, 0.055, Vector3.ZERO, glass)
			P.cylinder(root, 0.019, 0.035, Vector3(0, -0.006, 0), liquid)
		"wine":
			P.cylinder(root, 0.026, 0.006, Vector3(0, -0.085, 0), glass)
			P.cylinder(root, 0.005, 0.07, Vector3(0, -0.05, 0), glass)
			P.ellipsoid(root, Vector3(0.036, 0.042, 0.036), Vector3(0, 0.0, 0), glass)
			P.ellipsoid(root, Vector3(0.032, 0.024, 0.032), Vector3(0, -0.012, 0), liquid)
		"tall":
			P.cylinder(root, 0.030, 0.14, Vector3.ZERO, glass)
			P.cylinder(root, 0.027, 0.10, Vector3(0, -0.017, 0), liquid)
		_:
			P.cylinder(root, 0.036, 0.085, Vector3.ZERO, glass)
			P.cylinder(root, 0.032, 0.045, Vector3(0, -0.017, 0), liquid)
			if id==&"bar_drink_cherry":
				P.ellipsoid(root, Vector3.ONE*0.012, Vector3(0.012, 0.012, 0), P.material("#d4142c", 0.1, 0.3))


func playing() -> bool:
	return _elapsed<DURATION


## Startet das Cinematic für den lokalen Spieler (nachdem der Host die Bestellung bestätigt hat).
func serve(id: StringName) -> void:
	_drink = entry(id)
	_player = world.players.get_node_or_null(str(multiplayer.get_unique_id()))
	if _drink.is_empty() or not _player or playing():
		return
	world._show_panel(null)
	var main: Node3D = world.bar.rooms.rooms["A Bar-Hauptraum"]
	var spot := main.to_global(COUNTER_SPOT)
	_player.teleport_on_foot(spot+Vector3.UP*C.RIDER_CENTER)
	var vesper: Node3D = cast.member(cast.owner_id)
	var facing := (vesper.global_position-spot).slide(Vector3.UP).normalized() if vesper else -main.global_basis.z
	_player.rotation.y = atan2(-facing.x, -facing.z)
	_player._view_yaw = _player.rotation.y
	_player._sync_cameras()
	_player.input_enabled = false
	world.set_train_view(true)
	if vesper:
		vesper.serving = true
	if is_instance_valid(_glass):
		_glass.queue_free()
	_glass = Node3D.new()
	_glass.name = "Getränk"
	main.add_child(_glass)
	build_glass(_glass, _drink.id)
	world.bar.rooms._set_render_layer(_glass)
	_player.model.visible = true
	_player.gear.rig.visible = false
	_lit.clear()
	_light_player(true)
	_elapsed = 0.0
	_stage = 0
	_bars = 0.0
	_caption.text = "%s  ·  $%d" % [_drink.name, int(_drink.price)] if int(_drink.price)>0 else str(_drink.name)
	_layer.show()
	_camera.make_current()
	Sounds.play_at(self, &"bar_clink", spot+Vector3.UP*1.1, 9.0, -14.0)


func _process(delta: float) -> void:
	_time += delta
	if playing():
		_tick_cinematic(delta)
	elif _bars>0.0:
		_bars = move_toward(_bars, 0.0, delta*3.1)
		_layout()
		if _bars<=0.0 and _blackout<0.0:
			_layer.hide()
	_tick_drunk(delta)


func _tick_cinematic(delta: float) -> void:
	_elapsed += delta
	_player.model.visible = true
	_light_player(true)
	_bars = move_toward(_bars, 1.0, delta*3.1)
	_layout()
	var main: Node3D = world.bar.rooms.rooms["A Bar-Hauptraum"]
	var vesper: Node3D = cast.member(cast.owner_id)
	var counter_top := 1.115
	var from := main.to_global(Vector3(0.0, counter_top, -3.20))
	var to := main.to_global(Vector3(0.0, counter_top, -2.72))
	if _elapsed<SLIDE_END:
		var slide := smoothstep(0.35, 1.55, _elapsed)
		_glass.global_position = from.lerp(to, slide)+Vector3.UP*0.04
		_glass.visible = true
		# Einstellung 1: tief über die Theke, Vesper schiebt das Glas herüber.
		var low := main.to_global(Vector3(1.28, 1.38, -2.22))
		_camera.global_position = low.lerp(main.to_global(Vector3(1.10, 1.33, -2.34)), smoothstep(0.0, 1.0, _elapsed/SLIDE_END))
		_camera.look_at(main.to_global(Vector3(-0.12, 1.36, -3.05)).lerp(to, 0.35))
	elif _elapsed<DRINK_END:
		# Einstellung 2: seitliche Nahaufnahme, die eigene Figur trinkt.
		if _stage==0:
			_stage = 1
			_glass.visible = false
			var gear: Node = _player.gear
			gear.service_pose = Vector2(0, -6)
			gear.service_item = _drink.id
			var sip := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			sip.tween_property(gear, "service_pose:x", 1.0, DRINK_END-SLIDE_END-0.2)
			sip.tween_callback(gear.end_service_pose)
		var local := (_elapsed-SLIDE_END)/(DRINK_END-SLIDE_END)
		var side := _player.global_basis.x
		var head := _player.global_position+Vector3.UP*0.75
		# Blickrichtung der Figur: zur Theke (Vesper), also Kamera zwischen Figur und Theke, halbseitlich.
		var ahead := (vesper.global_position-_player.global_position).slide(Vector3.UP).normalized() if vesper else -_player.global_basis.z
		var across := ahead.cross(Vector3.UP).normalized()
		_camera.global_position = head+across*(0.62-local*0.1)+ahead*(1.15-local*0.15)+Vector3.UP*0.06
		_camera.look_at(head+ahead*0.08+Vector3.DOWN*0.1)
	else:
		# Einstellung 3: halbtotale, Vesper kommentiert.
		if _stage==1:
			_stage = 2
			_caption.text = "Vesper: „%s“" % SERVE_LINES.get(_drink.id, "Zum Wohl.")
			add_drink(float(_drink.strength))
		var local := (_elapsed-DRINK_END)/(DURATION-DRINK_END)
		var mid := _player.global_position.lerp(vesper.global_position if vesper else _player.global_position, 0.5)+Vector3.UP*1.0
		var wide := mid+main.global_basis.x*2.2+main.global_basis.z*1.6+Vector3.UP*0.35
		_camera.global_position = wide+main.global_basis.x*local*0.3
		_camera.look_at(mid)
	if _elapsed>=DURATION:
		_finish()


func _finish() -> void:
	if is_instance_valid(_glass):
		_glass.queue_free()
	var vesper: Node3D = cast.member(cast.owner_id)
	if vesper:
		vesper.serving = false
	if is_instance_valid(_player):
		_light_player(false)
		_player.gear.rig.visible = true
		_player.model.visible = _player.third_person and _player.camera_arm.get_hit_length()>0.85
		_player.input_enabled = world._active_panel==null
		if _player.third_person:
			_player.third_person_camera.make_current()
		else:
			_player.camera.make_current()
	world.set_train_view(false)


## Die eigene Figur bekommt für die Dauer der Nahaufnahmen das warme Barlicht.
func _light_player(on: bool) -> void:
	if on:
		# Auch nachträglich angehängte Requisiten (Glas in der Hand) mit ins Licht nehmen.
		for mesh: VisualInstance3D in _player.model.find_children("*", "VisualInstance3D", true, false):
			if not _lit.has(mesh):
				_lit[mesh] = mesh.layers
				mesh.layers |= C.LIGHT_LAYER
		return
	for mesh in _lit:
		if is_instance_valid(mesh):
			mesh.layers = _lit[mesh]
	_lit.clear()


func _layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var height := minf(viewport_size.y*0.098, 84.0)*smoothstep(0.0, 1.0, _bars)
	_top.size = Vector2(viewport_size.x, height)
	_top.position = Vector2.ZERO
	_bottom.position = Vector2(0, viewport_size.y-height)
	_bottom.size = Vector2(viewport_size.x, height)
	_caption.position = _bottom.position
	_caption.size = _bottom.size
	_caption.modulate.a = smoothstep(0.6, 1.0, _bars)
	_fade.size = viewport_size


# --- Rausch ------------------------------------------------------------------

func add_drink(strength: float) -> void:
	var before := level
	level = clampf(level+strength, 0.0, 1.3)
	var gear: Node = _player.get("gear") if is_instance_valid(_player) else null
	if gear and level>before:
		if level>=0.75 and before<0.75:
			gear.notice("Sternhagelvoll.")
		elif level>=0.45 and before<0.45:
			gear.notice("Betrunken.")
		elif level>=0.18 and before<0.18:
			gear.notice("Angeheitert.")
	elif gear and level<before:
		gear.notice("Der Kopf wird klarer.")


func state_label() -> String:
	if level>=0.75:
		return "Sternhagelvoll"
	if level>=0.45:
		return "Betrunken"
	if level>=0.18:
		return "Angeheitert"
	return "Nüchtern"


func _tick_drunk(delta: float) -> void:
	var player: Node3D = world.players.get_node_or_null(str(multiplayer.get_unique_id())) if world.players else null
	if not player:
		level = 0.0
	level = maxf(0.0, level-DECAY*delta)
	var amount := smoothstep(0.12, 1.0, level)
	_haze.visible = amount>0.01
	_haze_material.set_shader_parameter("amount", amount)
	_haze_material.set_shader_parameter("time", _time)
	if not player:
		return
	var roll := sin(_time*0.9)*0.06*amount+sin(_time*2.3)*0.015*amount
	for view: Camera3D in [player.camera, player.third_person_camera]:
		view.h_offset = sin(_time*0.7)*0.05*amount
		view.v_offset = sin(_time*1.1)*0.03*amount
		# Die Neigung vom Lehnen bleibt erhalten, der Schwips kommt obendrauf.
		view.rotation.z = roll+(player.lean_roll if view==player.camera else 0.0)
	# Schiefes Gehen: die Blickrichtung driftet langsam.
	if player.input_enabled and not playing():
		player._view_yaw = wrapf(player._view_yaw+sin(_time*0.45)*0.22*amount*delta, -PI, PI)
	if level>=1.0 and _blackout<0.0 and not playing() and not world.bar.transitioning():
		_blackout = 0.0
	if _blackout>=0.0:
		_blackout += delta
		_layer.show()
		_fade.modulate.a = smoothstep(0.0, 1.2, _blackout)*(1.0-smoothstep(2.6, 3.6, _blackout))
		if _blackout>=1.3 and _blackout-delta<1.3:
			player.teleport_on_foot(world.bar.outside)
			level = 0.55
			player.gear.notice("Vesper hat dich nach oben gebracht. Zu viel Höllenkirsch.")
		if _blackout>=3.6:
			_blackout = -1.0
			_fade.modulate.a = 0.0
			if _bars<=0.0:
				_layer.hide()
