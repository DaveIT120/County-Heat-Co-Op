extends Node3D
## Eine Händlerin, die heute nicht in der Bar arbeitet, sitzt verkleidet auf einer Parkbank in der Stadt.
## Ohne Hörner, Flügel und Schwanz, mit Sonnenbrille, Mütze und Mantel. Kommt ihr jemand zu nahe
## oder spricht sie an, wirft sie eine Rauchbombe und ist für den Rest des Tages verschwunden.

const Crew := preload("res://crew_model.gd")
const P := preload("res://prop_mesh.gd")
const S := preload("res://bar_cast/cast_style.gd")
const Sounds := preload("res://field_audio.gd")
const HIP := 0.69
const ACTS := {
	"phone": [-13.0, &"county_phone", 6.0],
	"read": [-8.0, &"park_book", 7.7],
	"smoke": [-18.0, &"blunt", 7.5],
	"drink": [-6.0, &"water_bottle", 3.4],
}
const COATS := ["#7a6a55", "#3b3f46", "#5b4a3f", "#2e3a33", "#6b5d6e"]
const CAPS := ["#2a2a2e", "#5a2f2f", "#38424f", "#4c4036"]

var data: GDScript
var id := ""
var action: StringName
var body: Node3D
var seat: Node3D
var gone := false
var _act := "phone"
var _time := 0.0
var _look := 0.0
var _smoke: CPUParticles3D


func setup(character: GDScript, bench: Node3D, side: float) -> void:
	data = character
	id = character.ID
	seat = bench
	name = "Verkleidet_%s" % id
	action = StringName("bar_cast_disguise_%s" % id)
	top_level = true
	global_transform = bench.global_transform.translated_local(Vector3(side*0.58, 0, 0.02))
	body = Crew.new()
	body.name = "Körper"
	add_child(body)
	body.defer_texture = true
	body.build(character.JACKET, false, "", character.APPEARANCE)
	S.disguise = true
	character.dress(body)
	S.disguise = false
	_dress_disguise()
	body.texture_up()
	body.scale = character.SCALE
	body.position.y = HIP
	var likes: Array = character.get("LIKES") if character.get("LIKES") is Array else []
	var options := []
	for like in likes:
		if ACTS.has(like):
			options.append(like)
	if options.is_empty():
		options = ["phone", "read"]
	_act = str(options[absi(hash([id, "park"]))%options.size()])
	P.area(self, Vector3(0.9, 1.5, 0.9), Vector3(0, 0.75, 0), action)
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_end = 90.0
	_time = float(absi(id.hash())%60)


func _dress_disguise() -> void:
	var pick := absi(id.hash())
	var coat: String = COATS[pick%COATS.size()]
	var cap: String = CAPS[(pick/7)%CAPS.size()]
	var head: Node3D = body._head
	var torso: Node3D = body._torso
	# Sonnenbrille
	for side in [-1.0, 1.0]:
		S.box(head, Vector3(0.064, 0.040, 0.012), Vector3(side*0.052, 0.180, -0.128), "#0d0d10", Vector3.ZERO, 0.0)
	S.box(head, Vector3(0.24, 0.012, 0.012), Vector3(0, 0.196, -0.128), "#1b1b1f")
	# Strickmütze
	S.box(head, Vector3(0.29, 0.10, 0.29), Vector3(0, 0.315, 0.01), cap)
	S.box(head, Vector3(0.30, 0.035, 0.30), Vector3(0, 0.262, 0.01), Color(cap).lightened(0.15))
	# Mantel mit hochgestelltem Kragen
	S.jacket(torso, coat, Color(coat).darkened(0.35), 0.08)
	S.high_collar(torso, coat, Color(coat).darkened(0.35))
	S.coat_tails(body, coat, Color(coat).darkened(0.35), 0.42)


func tick(delta: float, players: Array) -> void:
	if gone:
		return
	_time += delta
	var nearest := 1e9
	var target := Vector3.ZERO
	for player: Node3D in players:
		var distance := global_position.distance_to(player.global_position)
		if distance<nearest:
			nearest = distance
			target = player.global_position
	var wanted := 0.0
	if nearest<9.0:
		var local := to_local(target)
		wanted = clampf(atan2(-local.x, -local.z), -1.1, 1.1)
	_look = lerp_angle(_look, wanted, 1.0-exp(-4.0*delta))
	var spec: Array = ACTS[_act]
	var mode := Vector2(fposmod(_time/float(spec[2]), 1.0), float(spec[0])) if nearest>6.0 else Vector2(-1, 0)
	body.animate(delta, Vector2.ZERO, true, 0.0, 0.0, 0.0, 0, 1.0, &"", 0.0, -1.0, Vector3.ZERO,
		mode, spec[1] if mode.x>=0.0 else &"", Vector2.ZERO, _look)


## Rauchbombe: dicke Wolke, ein Knall, die Figur ist weg.
func vanish() -> void:
	if gone:
		return
	gone = true
	_smoke = CPUParticles3D.new()
	_smoke.name = "Rauchbombe"
	add_child(_smoke)
	_smoke.position = Vector3(0, 0.8, 0)
	_smoke.amount = 90
	_smoke.lifetime = 2.6
	_smoke.one_shot = true
	_smoke.explosiveness = 0.92
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_smoke.emission_sphere_radius = 0.35
	_smoke.direction = Vector3.UP
	_smoke.spread = 180.0
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 2.4
	_smoke.gravity = Vector3(0, 0.35, 0)
	_smoke.damping_min = 1.6
	_smoke.damping_max = 2.4
	_smoke.scale_amount_min = 0.7
	_smoke.scale_amount_max = 1.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1, 1.4))
	_smoke.scale_amount_curve = curve
	var puff := BoxMesh.new()
	puff.size = Vector3.ONE*0.34
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.42, 0.40, 0.44, 0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	puff.material = material
	_smoke.mesh = puff
	var fade := Gradient.new()
	fade.set_color(0, Color(0.55, 0.30, 0.38, 0.95))
	fade.set_color(1, Color(0.35, 0.33, 0.36, 0.0))
	_smoke.color_ramp = fade
	_smoke.emitting = true
	var flash := OmniLight3D.new()
	flash.light_color = Color("#ff6a3d")
	flash.light_energy = 3.0
	flash.omni_range = 4.0
	flash.position = Vector3(0, 0.9, 0)
	add_child(flash)
	create_tween().tween_property(flash, "light_energy", 0.0, 0.35)
	var hide_body := create_tween()
	hide_body.tween_interval(0.12)
	hide_body.tween_callback(func(): body.visible = false)
	hide_body.tween_interval(3.4)
	hide_body.tween_callback(queue_free)
	for area in find_children("*", "Area3D", true, false):
		area.set_deferred("monitorable", false)
		area.set_deferred("collision_layer", 0)
	Sounds.play_at(self, &"car_blast", global_position+Vector3.UP, 40.0, -20.0, 1.9)
	Sounds.play_at(self, &"swish", global_position+Vector3.UP, 20.0, -10.0, 0.8)
