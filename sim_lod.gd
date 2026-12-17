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

static var focus := PackedVector3Array()
static var tick := 0


func _init() -> void:
	name = "SimulationLOD"
	process_priority = -1000
	process_physics_priority = -1000


func _ready() -> void:
	# 3D-Schilder (Haltestellen, Namen, Preise …) nur in der Nähe zeichnen; Spieler-Namen bleiben.
	for label in get_tree().root.find_children("*", "Label3D", true, false):
		_limit_label(label)
	get_tree().node_added.connect(_limit_label)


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
	if camera:
		points.append(camera.global_position)
	focus = points


static func distance_squared(at: Vector3) -> float:
	if focus.is_empty():
		return 0.0
	var best := INF
	for point in focus:
		best = minf(best, point.distance_squared_to(at))
	return best


## 0 = nah, 1 = mittel, 2 = weit.
static func tier(at: Vector3, near := NEAR, mid := MID) -> int:
	var distance := distance_squared(at)
	return 0 if distance < near*near else 1 if distance < mid*mid else 2


## Für _physics_process: gibt die Zeit zurück, die dieser Knoten jetzt verarbeiten soll (die seit dem
## letzten echten Schritt aufgelaufene Zeit), oder 0.0, wenn er diesmal aussetzt.
## key trennt mehrere Zähler am selben Knoten (z. B. Auto-Physik und Einsatzlogik am selben Wagen).
static func step(node: Node3D, delta: float, near := NEAR, mid := MID, key := &"_lod_pending") -> float:
	var every := 1
	match tier(node.global_position, near, mid):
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
