extends Node3D
## Eine Figur der Bar: Crew-Körper, Kleidung aus der Figurdatei, Interaktion, Tagesablauf und Animation.
## Der Tagesablauf hängt nur von der synchronisierten Spielzeit ab. Host und Gast sehen dieselben Wege,
## ohne dass Positionen übertragen werden.

const Crew := preload("res://crew_model.gd")
const P := preload("res://prop_mesh.gd")
const Pack := preload("res://bar_cast/cast_pack.gd")
const LOOK_RANGE := 4.5
const STAND_UP := 1.0
## Tätigkeit -> [Modus im Crew-Modell, Requisite, Sekunden pro Durchlauf]
const ACTS := {
	"drink": [-6.0, &"bar_drink_cherry", 3.4],
	"phone": [-13.0, &"county_phone", 6.0],
	"smoke": [-18.0, &"blunt", 7.5],
	"read": [-8.0, &"park_book", 7.7],
	"stretch": [-7.0, &"", 5.3],
	"chat": [-14.0, &"", 2.3],
}

var data: GDScript
var id := ""
var body: Node3D
var seated := false
var action: StringName
var owner_role := false
var wander := true
var frozen := false
## Während einer Cinematic: sofort an den Heimplatz, kein Umherlaufen, kein Herumschauen.
var scripted := false
## Vesper serviert gerade ein Getränk (Cinematic): steht an seinem Platz, Hand an der Theke.
var serving := false
var state := {}
var _home: Array
var _points: Array = []
var _hub := Vector3.ZERO
var _time := 0.0
var _look := 0.0
var _seat := 1.0
var _yaw := 0.0
var _last_position := Vector3.ZERO


func setup(character: GDScript, spot: Array, rooms: Node3D) -> void:
	data = character
	id = character.ID
	owner_role = character.ROLE=="owner"
	name = "Figur_%s" % id
	action = StringName("bar_cast_%s" % id)
	_home = spot
	var room: Node3D = rooms.rooms[spot[0]]
	room.add_child(self)
	position = spot[1]
	rotation.y = spot[2]
	_yaw = spot[2]
	seated = spot[3]
	_seat = 1.0 if seated else 0.0
	var area: Dictionary = Pack.POINTS.get("Hinter der Theke" if owner_role else str(spot[0]), {})
	_points = area.get("points", [])
	_hub = area.get("hub", spot[1])
	body = Crew.new()
	body.name = "Körper"
	add_child(body)
	body.defer_texture = true
	body.build(character.JACKET, false, "", character.APPEARANCE)
	character.dress(body)
	body.texture_up()
	body.scale = character.SCALE
	body.position.y = float(spot[4]) if seated else 0.84*character.SCALE.y
	var height: float = 1.75*character.SCALE.y
	P.area(self, Vector3(0.80, height, 0.80), Vector3(0, height*0.5, 0), action)
	var blocker := StaticBody3D.new()
	blocker.name = "Kollision"
	add_child(blocker)
	P.solid_box(blocker, Vector3(0.42, height, 0.42), Vector3(0, height*0.5, 0))
	rooms._set_render_layer(self)
	_time = randf_range(0.0, 6.0)
	_last_position = position


func _likes() -> Array:
	var likes: Variant = data.get("LIKES")
	return likes if likes is Array and not likes.is_empty() else ["phone", "drink"]


## Zustand der Figur zur Spielzeit t: Position, Blickrichtung, Sitzanteil und Tätigkeit.
func plan(t: float) -> Dictionary:
	var home: Vector3 = _home[1]
	var home_yaw: float = _home[2]
	var cycle := Pack.CYCLE
	var offset := float(absi(id.hash())%1000)*0.37
	var slot := floori((t+offset)/cycle)
	var local := fposmod(t+offset, cycle)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, slot])
	var likes := _likes()
	var home_act: String = "idle" if rng.randf()<0.45 else str(likes[rng.randi()%likes.size()])
	var result := {"pos": home, "yaw": home_yaw, "seat": 1.0 if seated else 0.0, "act": home_act, "home": true, "walking": false}
	if local<4.0 or local>cycle-3.0:
		result.act = "idle"
	var chance: float = float(data.get("WANDER")) if data.get("WANDER")!=null else Pack.WANDER
	if not wander or _points.is_empty() or rng.randf()>chance:
		return result
	var target: Dictionary = _points[rng.randi()%_points.size()]
	var exits: Array = _home[5]
	var start: Vector3 = exits[0] if not exits.is_empty() else home
	var route: Array = [start]
	route.append_array(exits.slice(1))
	route.append(_hub)
	route.append_array(target.via)
	route.append(target.at)
	var cleaned: Array = [route[0]]
	for point in route.slice(1):
		if point.distance_to(cleaned[-1])>0.05:
			cleaned.append(point)
	var length := 0.0
	for i in cleaned.size()-1:
		length += cleaned[i].distance_to(cleaned[i+1])
	var rise := STAND_UP if seated else 0.0
	var walk := length/Pack.WALK_SPEED
	var stay := cycle-2.0*(walk+rise)-2.0
	if stay<5.0:
		return result
	var act: String = str(target.act) if rng.randf()<0.6 else str(likes[rng.randi()%likes.size()])
	result.home = false
	result.act = "idle"
	if local<rise:
		var up := smoothstep(0.0, rise, local)
		result.seat = 1.0-up
		result.pos = home.lerp(start, up)
		return result
	var out_end := rise+walk
	var back_start := out_end+stay
	if local<out_end or (local>=back_start and local<back_start+walk):
		var forward := local<out_end
		var along := (local-rise)/walk if forward else 1.0-(local-back_start)/walk
		var walked := clampf(along, 0.0, 1.0)*length
		for i in cleaned.size()-1:
			var a: Vector3 = cleaned[i]
			var b: Vector3 = cleaned[i+1]
			var piece := a.distance_to(b)
			if walked<=piece or i==cleaned.size()-2:
				var heading := (b-a) if forward else (a-b)
				result.pos = a.lerp(b, clampf(walked/maxf(piece, 0.001), 0.0, 1.0))
				result.yaw = atan2(-heading.x, -heading.z)
				result.seat = 0.0
				result.walking = true
				return result
			walked -= piece
	if local>=out_end and local<back_start:
		result.pos = target.at
		result.yaw = target.yaw
		result.seat = 0.0
		result.act = act
		result.at = target.name
		return result
	var down := smoothstep(0.0, rise, local-(back_start+walk)) if seated else 1.0
	result.seat = down if seated else 0.0
	result.pos = start.lerp(home, down)
	return result


func tick(delta: float, players: Array, t: float) -> void:
	_time += delta
	if scripted:
		state = {"pos": _home[1], "yaw": _home[2], "seat": 1.0 if seated else 0.0, "act": "idle", "home": true, "walking": false}
		position = _home[1]
		_last_position = position
		_yaw = float(_home[2])
	elif serving:
		state = {"pos": _home[1], "yaw": _home[2], "seat": 0.0, "act": "idle", "home": true, "walking": false}
	elif not frozen or state.is_empty():
		state = plan(t)
	var target_pos: Vector3 = state.pos
	position = target_pos if position.distance_to(target_pos)>1.5 else position.lerp(target_pos, minf(1.0, delta*10.0))
	_yaw = lerp_angle(_yaw, float(state.yaw), minf(1.0, delta*(6.0 if state.walking else 3.0)))
	rotation.y = _yaw
	_seat = move_toward(_seat, float(state.seat), delta*2.5)
	var hip: float = float(_home[4]) if seated else 0.84*data.SCALE.y
	body.position.y = lerpf(0.84*data.SCALE.y, hip, _seat)
	var motion := (position-_last_position)/maxf(delta, 0.001)
	_last_position = position
	var parent_basis: Basis = get_parent().global_basis
	var local_motion: Vector3 = global_basis.inverse()*(parent_basis*motion)
	var target := 0.0
	if not state.walking:
		var nearest := LOOK_RANGE*LOOK_RANGE
		for player: Node3D in players:
			var gap := player.global_position.distance_squared_to(global_position)
			if gap<nearest:
				nearest = gap
				var local := to_local(player.global_position)
				target = clampf(atan2(-local.x, -local.z), -1.0, 1.0)
	if scripted:
		target = 0.0
	_look = lerp_angle(_look, target, minf(1.0, delta*4.0))
	_animate_extras()
	var pitch := sin(_time*0.7)*0.04
	var planar := Vector2(local_motion.x, local_motion.z)
	var act: String = state.act
	if act=="look":
		pitch = 0.12+sin(_time*0.5)*0.05
	if _seat>0.5:
		var seated_mode := Vector2(-1, -12)
		var prop := &""
		if act in ["phone", "read"]:
			var spec: Array = ACTS[act]
			seated_mode = Vector2(fposmod(_time/float(spec[2]), 1.0), float(spec[0]))
			prop = spec[1]
		body.animate(delta, Vector2.ZERO, true, pitch, 0.0, 0.0, 0, _seat, &"", 0.0, -1.0, Vector3.ZERO,
			seated_mode, prop, Vector2.ZERO, _look)
		return
	if ACTS.has(act) and not state.walking:
		var spec: Array = ACTS[act]
		var mode := float(spec[0])
		if act=="chat":
			mode -= float(absi(id.hash())%3)
		body.animate(delta, planar, true, pitch, _look, 0.0, 0, 0.0, &"", 0.0, -1.0, Vector3.ZERO,
			Vector2(fposmod(_time/float(spec[2]), 1.0), mode), spec[1])
		return
	if str(data.IDLE)=="smoke" and state.home and not state.walking:
		body.animate(delta, planar, true, pitch, _look, 0.0, 0, 0.0, &"", 0.0, -1.0, Vector3.ZERO,
			Vector2(fposmod(_time/7.5, 1.0), -18), &"blunt")
		return
	body.animate(delta, planar, true, pitch, _look, 0.0)
	if state.walking or not state.home:
		return
	if serving:
		body._reach_hand(1, Vector3(0.12, 0.24, -0.42), 1.0)
		body._reach_hand(0, Vector3(-0.19, 0.20, -0.30), 1.0)
		return
	match str(data.IDLE):
		"counter":
			body._reach_hand(0, Vector3(-0.19, 0.20, -0.30), 1.0)
			body._reach_hand(1, Vector3(0.19, 0.20, -0.30), 1.0)
		"arms_crossed":
			body._reach_hand(0, Vector3(0.10, 0.25, -0.17), 1.0)
			body._reach_hand(1, Vector3(-0.10, 0.22, -0.19), 1.0)
		"watch":
			var lift := smoothstep(0.0, 0.15, fposmod(_time/9.0, 1.0))*(1.0-smoothstep(0.40, 0.55, fposmod(_time/9.0, 1.0)))
			body._reach_hand(1, Vector3(0.16, 0.10, -0.20).lerp(Vector3(0.05, 0.30, -0.30), lift), 1.0)
			body._head.rotation.x = lerpf(body._head.rotation.x, -0.35, lift)
		"sway":
			var sway := sin(_time*1.1)
			body._hips.rotation.z = sway*0.06
			body._torso.rotation.z = -sway*0.04
			body._reach_hand(0, Vector3(-0.05, 0.02, -0.16), 0.9)
			body._reach_hand(1, Vector3(0.05, 0.02, -0.16), 0.9)
			body._head.rotation.z = sin(_time*0.8+0.6)*0.12
		"fidget":
			body._hips.rotation.z = sin(_time*1.3)*0.05
			body._reach_hand(1, Vector3(0.21, 0.02, -0.04), 0.85)
			body._head.rotation.z = sin(_time*0.9)*0.10


func stand_point() -> Vector3:
	return to_global(Vector3(0, 0, -1.9))


## Flügel schlagen leicht und strecken sich ab und zu, der Schwanz pendelt. Beim Gehen schneller.
func _animate_extras() -> void:
	var walking: bool = state.get("walking", false)
	var stretch := fposmod(_time+float(id.hash()%7), 11.0)
	var flare := smoothstep(0.0, 0.5, stretch)*(1.0-smoothstep(1.2, 2.0, stretch))
	for wing: Node3D in body.get_meta("wings", []):
		var side: float = wing.get_meta("side")
		var beat := sin(_time*(3.2 if walking else 1.8))*(0.16 if walking else 0.10)+flare*sin(_time*9.0)*0.22
		wing.rotation = Vector3(0.0, side*(0.18+beat+flare*0.35), side*flare*0.25)
	if body.has_meta("tail"):
		var tail: Node3D = body.get_meta("tail")
		var speed := 2.4 if walking else 1.3
		tail.rotation = Vector3(sin(_time*0.9)*0.12, 0.0, sin(_time*speed)*(0.45 if walking else 0.30))
