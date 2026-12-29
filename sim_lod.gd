extends Node
## Simulationsweite wie in GTA: Was nah an einem Spieler ist, läuft in jedem Physikschritt. Weiter weg
## rechnen Figuren, Autos und Fahrzeuge nur noch alle paar Schritte (mit der aufgelaufenen Zeit, damit
## sie nicht langsamer werden), ganz weit weg nur noch selten. Züge und Busse sind ausgenommen, die
## fahren immer nach Fahrplan.
##
## Der Knoten hängt einmal in der Welt (coop.gd) und sammelt vor allen anderen die Positionen aller
## Spieler und der Kamera. Alle anderen fragen über die statischen Funktionen.

const NEAR := 70.0
const MID := 170.0
const MID_EVERY := 4
const FAR_EVERY := 15

## Teile, die auf dem Bildschirm kleiner als etwa 1,3 Pixel wären (1280×800, normales Sichtfeld), werden
## nicht gezeichnet: Sichtweite = Diagonale × SPECK. Figuren sind ausgenommen, große Teile sowieso.
const SPECK := 450.0
const SPECK_MIN := 60.0
const SPECK_BATCH := 600

static var focus := PackedVector3Array()
static var tick := 0
## Während einer Szene stehen Figuren und Autos rund um diesen Ort still: {at, reach, until (ms)}
static var _held := {}
var _unsized: Array[WeakRef] = []


func _init() -> void:
	name = "SimulationLOD"
	process_priority = -1000
	process_physics_priority = -1000


func _ready() -> void:
	# 3D-Schilder (Haltestellen, Namen, Preise …) nur in der Nähe zeichnen; Spieler-Namen bleiben.
	for label in get_tree().root.find_children("*", "Label3D", true, false):
		_limit_label(label)
	get_tree().node_added.connect(_limit_label)
	for mesh in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		_limit_speck(mesh)
	get_tree().node_added.connect(_queue_speck)


func _queue_speck(node: Node) -> void:
	# Größe und Lage stehen beim Einhängen oft noch nicht fest; _process holt sie im nächsten Bild nach.
	if node is MeshInstance3D or node is MultiMeshInstance3D:
		_unsized.append(weakref(node))


func _process(_delta: float) -> void:
	for index in mini(SPECK_BATCH, _unsized.size()):
		var mesh := _unsized.pop_back().get_ref() as GeometryInstance3D
		if mesh and mesh.is_inside_tree():
			_limit_speck(mesh)


## Begrenzt die Sichtweite aller Teile unter root. Für Innenräume und Technik, die man aus größerer
## Entfernung ohnehin nicht sehen kann (hinter Wänden, unter der Erde).
static func cap_range(root: Node, limit: float) -> void:
	for mesh: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if mesh.visibility_range_end <= 0.0 or mesh.visibility_range_end > limit:
			mesh.visibility_range_end = limit


func _limit_speck(mesh: GeometryInstance3D) -> void:
	if mesh is Label3D:
		return
	var size := (mesh.global_transform * mesh.get_aabb()).size.length()
	if size <= 0.0 or size > 6.0:
		return
	var casts := mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Der Schatten von Knöpfen, Pupillen, Spiegeln oder Radmuttern liegt im Schatten des Ganzen.
	if casts and size < 0.16:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var walk: Node = mesh.get_parent()
	while walk:
		if walk.has_method("raise_hands"):
			# Passanten und Beamte werfen den Schatten eines einzigen unsichtbaren Körpers (crew_model.gd build).
			if casts and walk.get("npc_render"):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return
		if walk is SubViewport or walk is Camera3D or walk.is_in_group("county_actor"):
			return
		if casts and size < 0.98 and walk.is_in_group("county_vehicle") and not walk.is_in_group("two_wheeler"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			break
		walk = walk.get_parent()
	if mesh.visibility_range_end <= 0.0 and mesh.visibility_range_begin <= 0.0:
		mesh.visibility_range_end = maxf(SPECK_MIN, size * SPECK)


func _limit_label(node: Node) -> void:
	var label := node as Label3D
	if not label or label.visibility_range_end > 0.0:
		return
	var players: Node = get_parent().get("players") if get_parent() else null
	if players and players.is_ancestor_of(label):
		return
	label.visibility_range_end = 70.0


func _physics_process(_delta: float) -> void:
	tick += 1
	var points := PackedVector3Array()
	var world := get_parent()
	var players: Node = world.get("players") if world else null
	if players:
		for player in players.get_children():
			if player is Node3D:
				points.append((player as Node3D).global_position)
	var camera := get_viewport().get_camera_3d()
	_view = []
	if camera:
		points.append(camera.global_position)
		_view = camera.get_frustum()
	_alone = multiplayer.get_peers().is_empty()
	focus = points


static func hold(at: Vector3, reach: float, seconds: float) -> void:
	_held = {"at":at,"reach":reach*reach,"until":Time.get_ticks_msec()+roundi(seconds*1000.0)}


static func release() -> void:
	_held = {}


static func held(at: Vector3) -> bool:
	return not _held.is_empty() and Time.get_ticks_msec()<int(_held.until) and at.distance_squared_to(_held.at)<float(_held.reach)


static func distance_squared(at: Vector3) -> float:
	if focus.is_empty():
		return 0.0
	var best := INF
	for point in focus:
		best = minf(best, point.distance_squared_to(at))
	return best


## Fällt das Spiel unter 60 FPS, führt Godot mehrere Physikschritte pro Bild aus. Figuren und
## Einsätze so oft zu rechnen, wie man sie gar nicht sieht, macht das Bild nur noch langsamer.
## Gibt pro gezeichnetem Bild einmal die aufgelaufene Zeit zurück, sonst 0.0.
static func per_frame(node: Node, delta: float) -> float:
	var frame := Engine.get_process_frames()
	var pending: float = node.get_meta(&"_frame_pending", 0.0) + delta
	if int(node.get_meta(&"_frame_last", -1)) == frame:
		node.set_meta(&"_frame_pending", pending)
		return 0.0
	node.set_meta(&"_frame_last", frame)
	node.set_meta(&"_frame_pending", 0.0)
	return minf(pending, 0.1)


static var _view: Array[Plane] = []
static var _alone := true
const ASIDE := 30.0
const ASIDE_EVERY := 3


## Liegt die Kugel im Bild der Kamera? Ohne Kamera gilt alles als sichtbar.
static func seen(at: Vector3, radius: float) -> bool:
	for plane in _view:
		if plane.distance_to(at)>radius:
			return false
	return true


## Außerhalb des Bilds und weiter als ASIDE von allen Spielern weg. Mit Mitspielern nie, denn deren Blick kennt der Host nicht.
static func aside(at: Vector3, radius: float) -> bool:
	return _alone and not seen(at,radius) and distance_squared(at)>ASIDE*ASIDE


## 0 = nah, 1 = mittel, 2 = weit.
static func tier(at: Vector3, near := NEAR, mid := MID) -> int:
	var distance := distance_squared(at)
	return 0 if distance < near*near else 1 if distance < mid*mid else 2


## Für _physics_process: gibt die Zeit zurück, die dieser Knoten jetzt verarbeiten soll (die seit dem
## letzten echten Schritt aufgelaufene Zeit), oder 0.0, wenn er diesmal aussetzt.
## key trennt mehrere Zähler am selben Knoten (z. B. Auto-Physik und Einsatzlogik am selben Wagen).
static func step(node: Node3D, delta: float, near := NEAR, mid := MID, key := &"_lod_pending") -> float:
	var every := 1
	var at := node.global_position
	match tier(at, near, mid):
		0:
			# Hinter dem Rücken und nicht direkt daneben reicht jeder dritte Schritt, das sieht niemand.
			if aside(at,3.0):
				every = ASIDE_EVERY
		1: every = MID_EVERY
		2: every = FAR_EVERY
	var pending: float = node.get_meta(key, 0.0) + delta
	if every > 1 and (tick + node.get_instance_id()) % every != 0:
		node.set_meta(key, pending)
		return 0.0
	if node.has_meta(key):
		node.remove_meta(key)
	# Nie mehr als eine Viertelsekunde auf einmal, sonst springen Fahrzeuge durch Wände.
	return minf(pending, 0.25)
