extends Node3D
## Polizeihubschrauber: gleicher Aufbau wie der fliegbare Hubschrauber (field_helicopter.gd), in
## Polizeifarben. Sein roter Suchkreis folgt dem Verdächtigen; gesehen wird nur, wer im Kreis steht und
## kein Dach und keine Brücke über sich hat. Der Kreis besteht aus Strahlen vom Hubschrauber aus und
## bleibt deshalb von selbst auf dem obersten Hindernis liegen.

const Props := preload("res://prop_mesh.gd")
const Craft := preload("res://field_helicopter.gd")
const Merge := preload("res://static_merge.gd")
const CIRCLE := 7.0
const RINGS := [0.0, 0.48, 0.91, 1.0]
const SEGMENTS := 24
const LAMP := Vector3(0, 0.30, -1.90)
const SEARCH_RADIUS := 22.0
## Treffer bis zum Absturz (Scharfschützen- und schwere MG-Treffer zählen dreifach).
const HEALTH := 24
const FLANK := 9.0
const RED := Color(1.0, 0.09, 0.10)

var rotor: Node3D
var tail_rotor: Node3D
var light: SpotLight3D
var angle := 0.0
var altitude_at := 0.0
var cruise_y := 58.0
## Mitte des Suchkreises, auf Höhe der Figur.
var aim := Vector3.INF
var in_sight := false
## Platz im Verband: 0 hält den Kreis auf dem Verdächtigen, 1 und 2 sichern daneben ab.
var slot := 0
var health := HEALTH
var downed := false
var _fall := Vector3.ZERO
var _spin := 0.0
var _landed := false
var _body: AnimatableBody3D
var _fx: Node3D
var _boom: AudioStreamPlayer3D
var next_sight := 0.0
var next_sync := 0.0
var _search := 0.0
var _host_at := Vector3.INF
var _host_heading := 0.0
var _host_aim := Vector3.INF
var _circle: MeshInstance3D
var _query := PhysicsRayQueryParameters3D.new()
var _drawn := Vector3.INF


func _ready() -> void:
	_query.collision_mask = 1
	var paint := Props.material("#e4e8ea",0.30,0.42)
	var blue := Props.material("#1f4a86",0.30,0.42)
	var dark := Props.material("#20262c")
	var shell := Craft.build_shell(self,paint)
	rotor = shell.rotor
	tail_rotor = shell.tail
	for side in [-1,1]:
		Props.box(self,Vector3(0.02,0.24,2.86),Vector3(side*1.115,0.80,-0.10),blue)
		Props.box(self,Vector3(0.02,0.26,1.00),Vector3(side*0.253,1.60,4.05),blue)
		# Besatzung, damit das Cockpit nicht leer ist.
		Props.box(self,Vector3(0.40,0.52,0.26),Vector3(side*0.49,1.30,-0.42),blue)
		Props.ellipsoid(self,Vector3(0.15,0.17,0.16),Vector3(side*0.49,1.74,-0.44),dark)
		var label := Label3D.new()
		label.text = "POLIZEI"
		label.font_size = 96
		label.pixel_size = 0.0042
		label.outline_size = 0
		label.modulate = Color("#1f4a86")
		label.position = Vector3(side*0.262,1.56,2.30)
		label.rotation.y = side*PI/2
		label.double_sided = false
		add_child(label)
	Props.box(self,Vector3(0.20,0.62,0.64),Vector3(0,2.05,5.08),blue)
	Props.cylinder(self,0.21,0.26,LAMP,dark)
	Merge.merge(self,[rotor,tail_rotor])
	Merge.merge(rotor)
	Merge.merge(tail_rotor)
	angle = slot*TAU/3.0
	# Nur Kugeln treffen diesen Körper; für Autos, Figuren und Sichtlinien ist er Luft.
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = preload("res://car_wheel.gd").SHOT_LAYER
	_body.collision_mask = 0
	_body.set_meta("air_unit",self)
	add_child(_body)
	Props.solid_box(_body,Vector3(2.4,2.3,4.4),Vector3(0,1.25,-0.23))
	Props.solid_box(_body,Vector3(0.7,1.0,3.8),Vector3(0,1.55,3.5))
	_fx = preload("res://car_damage_effect.gd").new()
	_fx.position = Vector3(0,2.0,0.9)
	_fx.scale = Vector3.ONE*2.0
	add_child(_fx)
	_boom = AudioStreamPlayer3D.new()
	_boom.bus = &"Effects"
	_boom.stream = preload("res://field_audio.gd").track(&"car_blast")
	_boom.max_distance = 160.0
	_boom.unit_size = 14.0
	add_child(_boom)
	set_physics_process(false)
	light = SpotLight3D.new()
	light.position = LAMP
	light.spot_range = 155.0
	light.spot_angle = 9.0
	light.light_energy = 4.0
	light.light_color = Color("#ff4a45")
	light.visible = false
	add_child(light)
	_circle = MeshInstance3D.new()
	_circle.top_level = true
	_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.vertex_color_use_as_albedo = true
	_circle.material_override = skin
	add_child(_circle)
	_circle.global_transform = Transform3D.IDENTITY


func patrol(lead: Vector3, now: float, delta: float, _night: bool) -> void:
	rotor.rotate_y(delta*31.0)
	tail_rotor.rotate_x(delta*38.0)
	if not lead.is_finite():
		return
	angle = fposmod(angle+delta*0.29,TAU)
	var destination := lead+Vector3(cos(angle)*41.0,0,sin(angle)*41.0)
	if now>=altitude_at:
		altitude_at = now+0.32
		var ahead := global_position.move_toward(destination,30.0)
		var space := get_world_3d().direct_space_state
		cruise_y = maxf(54.0,lead.y+40.0)+slot*7.0
		for point in [global_position,ahead,destination]:
			var query := PhysicsRayQueryParameters3D.create(Vector3(point.x,240,point.z),Vector3(point.x,-8,point.z),1)
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				cruise_y = maxf(cruise_y,float(hit.position.y)+27.0+slot*7.0)
	destination.y = cruise_y
	if global_position.y<cruise_y-4.0:
		destination.x = global_position.x
		destination.z = global_position.z
	var direction := global_position.direction_to(destination)
	global_position = global_position.move_toward(destination,25.0*delta)
	if Vector2(direction.x,direction.z).length_squared()>0.05:
		rotation.y = lerp_angle(rotation.y,atan2(-direction.x,-direction.z),1.0-exp(-2.2*delta))


## Führt den Kreis nach (Host): auf den Verdächtigen, solange er zu sehen ist, sonst in immer größeren
## Runden um die letzte bekannte Stelle. unseen = Sekunden seit dem letzten Sichtkontakt.
func track(lead: Vector3, unseen: float, delta: float) -> void:
	if not lead.is_finite():
		return
	var target := lead
	_search = fposmod(_search+delta*0.6,TAU)
	var reach := minf((unseen-1.5)*3.0,SEARCH_RADIUS) if unseen>1.5 else 0.0
	if slot>0:
		reach = maxf(reach,FLANK)
	var turn := _search+slot*TAU/3.0
	target += Vector3(cos(turn),0,sin(turn))*reach
	if not aim.is_finite():
		aim = target
	aim = aim.move_toward(target,clampf(aim.distance_to(target)*5.0,10.0,34.0)*delta)


func receive_pose(at: Vector3, heading: float, circle: Vector3) -> void:
	_host_at = at
	_host_heading = heading
	_host_aim = circle


## Mitspieler zeigen denselben Hubschrauber und denselben Kreis wie der Host.
func follow_host(delta: float) -> void:
	if not _host_at.is_finite():
		return
	var blend := 1.0-exp(-9.0*delta)
	global_position = _host_at if global_position.distance_squared_to(_host_at)>900.0 else global_position.lerp(_host_at,blend)
	rotation.y = lerp_angle(rotation.y,_host_heading,blend)
	if _host_aim.is_finite():
		aim = aim.lerp(_host_aim,1.0-exp(-14.0*delta)) if aim.is_finite() and aim.distance_squared_to(_host_aim)<900.0 else _host_aim


func sees(suspect: Node3D) -> bool:
	if not aim.is_finite():
		return false
	var at := suspect.global_position
	if Vector2(at.x-aim.x,at.z-aim.z).length()>CIRCLE:
		return false
	var ignored := _own_vehicle(suspect)
	return _ray(lamp_position(),at+Vector3.UP*0.55,ignored).is_empty()


func lamp_position() -> Vector3:
	return to_global(LAMP-Vector3.UP*0.25)


## Das Auto des Verdächtigen verdeckt ihn nicht.
func _own_vehicle(suspect: Node3D) -> Array[RID]:
	var ignored: Array[RID] = []
	var car: Node3D = suspect.get("vehicle") if suspect else null
	if is_instance_valid(car) and car is CollisionObject3D and suspect.get("car_pose")>0.03:
		ignored.append(car.get_rid())
	return ignored


func _ray(from: Vector3, to: Vector3, ignored: Array[RID]) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var ray := _query
	ray.from = from
	ray.to = to
	ray.exclude = ignored
	var hit := space.intersect_ray(ray)
	# Autos sind keine Dächer: Der Kreis liegt unter ihnen auf der Straße.
	for _car in 3:
		if hit.is_empty() or not hit.collider.is_in_group("county_vehicle"):
			break
		ignored.append(hit.rid)
		ray.exclude = ignored
		hit = space.intersect_ray(ray)
	return hit


## Auftreffpunkte des Lichtkegels, Ring für Ring. Vector3.INF, wo der Strahl nichts trifft.
func footprint(suspect: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var from := lamp_position()
	var ignored := _own_vehicle(suspect)
	for ring: float in RINGS:
		for segment in (1 if ring==0.0 else SEGMENTS):
			var turn := segment*TAU/SEGMENTS
			var through := aim+Vector3(cos(turn),0,sin(turn))*ring*CIRCLE
			var hit := _ray(from,from+(through-from)*1.5,ignored)
			points.append(hit.position+hit.normal*0.2 if not hit.is_empty() else Vector3.INF)
	return points


## Schaden anzeigen: ab halber Panzerung brennt das Triebwerk.
func show_damage(left: int) -> void:
	health = left
	if health<=HEALTH/2 and not _landed:
		_fx.set_state(true,false)


## Abschuss: trudelt brennend zu Boden und explodiert dort. Läuft auf jedem Rechner für sich.
func fall(at: Vector3, heading: float) -> void:
	downed = true
	in_sight = false
	global_position = at
	rotation.y = heading
	_fall = -global_basis.z*9.0
	_fx.set_state(true,false)
	_circle.hide()
	light.hide()
	_body.queue_free()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not downed or _landed:
		return
	_spin = move_toward(_spin,4.6,delta*3.4)
	_fall.y = maxf(_fall.y-11.0*delta,-38.0)
	rotation.y += _spin*delta
	rotation.z = move_toward(rotation.z,0.42,delta*0.35)
	rotation.x = move_toward(rotation.x,-0.30,delta*0.25)
	rotor.rotate_y(delta*17.0)
	var next := global_position+_fall*delta
	_query.exclude = []
	_query.from = global_position+Vector3.UP
	_query.to = next
	var hit := get_world_3d().direct_space_state.intersect_ray(_query)
	if hit.is_empty() and next.y>-20.0:
		global_position = next
		return
	_landed = true
	if not hit.is_empty():
		global_position = hit.position+Vector3.UP*0.25
	_fx.scale = Vector3.ONE*3.4
	_fx.set_state(false,true)
	_fx.blast()
	_boom.play()
	if multiplayer.is_server():
		for actor in get_tree().get_nodes_in_group("county_actor"):
			if actor.global_position.distance_squared_to(global_position)<100.0:
				actor.receive_blast(global_position+Vector3.UP,10.0,0)
	get_tree().create_timer(14.0).timeout.connect(queue_free)


func draw_circle(suspect: Node3D, night: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	var shown := aim.is_finite() and not get_viewport().disable_3d and camera!=null and camera.global_position.distance_squared_to(aim)<190.0*190.0
	light.visible = night and shown
	_circle.visible = shown
	if not shown:
		return
	if light.visible:
		light.look_at(aim,Vector3.FORWARD)
	# Jedes vierte Bild neu abtasten, reihum je Hubschrauber. Dazwischen wandert der Kreis als Ganzes mit.
	if _drawn.is_finite() and (Engine.get_process_frames()+slot)%4!=0 and aim.distance_squared_to(_drawn)<4.0:
		_circle.global_position = aim-_drawn
		return
	_drawn = aim
	_circle.global_position = Vector3.ZERO
	_circle.mesh = _circle_mesh(footprint(suspect))


func _circle_mesh(points: PackedVector3Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var fill := Color(RED,0.20)
	var rim := Color(RED,0.72)
	for ring in range(1,RINGS.size()):
		var color := rim if ring==RINGS.size()-1 else fill
		var width: float = (RINGS[ring]-RINGS[ring-1])*CIRCLE
		var arc: float = RINGS[ring]*CIRCLE*TAU/SEGMENTS
		# Liegen Nachbarpunkte viel weiter auseinander als im flachen Kreis, läuft dazwischen eine Dachkante.
		var limit := 2.3*Vector2(width,arc).length()
		for segment in SEGMENTS:
			var next := (segment+1)%SEGMENTS
			var outer := 1+(ring-1)*SEGMENTS
			var a := points[outer+segment]
			var b := points[outer+next]
			var c := points[0] if ring==1 else points[outer-SEGMENTS+segment]
			var d := c if ring==1 else points[outer-SEGMENTS+next]
			_triangle(a,b,c,limit,color,vertices,colors)
			if ring>1:
				_triangle(b,d,c,limit,color,vertices,colors)
	if vertices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh


func _triangle(a: Vector3, b: Vector3, c: Vector3, limit: float, color: Color, vertices: PackedVector3Array, colors: PackedColorArray) -> void:
	if not (a.is_finite() and b.is_finite() and c.is_finite()):
		return
	if a.distance_to(b)>limit or b.distance_to(c)>limit or c.distance_to(a)>limit:
		return
	# Steile Stücke wären Vorhänge zwischen Dach und Boden statt Licht auf einer Fläche.
	if absf((b-a).cross(c-a).normalized().y)<0.72:
		return
	for point: Vector3 in [a,b,c]:
		vertices.append(point)
		colors.append(color)
