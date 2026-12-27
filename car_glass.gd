extends Node3D
## Scheiben eines Autos: Windschutzscheibe, Heck, links, rechts. Kugeln machen sie kaputt; Stufe 2 bis 4 hält ein paar
## Treffer aus, Stufe 5 jede Kugel (nur Explosionen nicht). Die Stufe steht klein unten links auf dem Glas.
## Eingebaute Teile: installed_parts "windshield" und "windows" (vehicle_parts.gd).

const Parts := preload("res://vehicle_parts.gd")
const Body := preload("res://civilian_car_body.gd")
const Sounds := preload("res://field_audio.gd")
const SHADER := preload("res://car_glass.gdshader")
enum { FRONT, REAR, LEFT, RIGHT }
const NAMES := ["Windschutzscheibe","Heckscheibe","Seitenscheibe links","Seitenscheibe rechts"]
## Was eine Scheibe je Stufe aushält, in Pistolentreffern.
const HOLDS := [1.0,5.0,11.0,24.0,INF]
const FORCE := {&"pistol":1.0,&"revolver":1.6,&"smg":0.9,&"bullpup":1.4,&"carbine":1.8,&"rifle":2.4,&"bolt":3.4,&"lever":2.6,&"pump":0.55,&"tube":0.55,&"break":0.6,&"belt":2.0,&"mounted":4.5}

var car: Node3D
## Schaden 0 bis 1 je Scheibe, 1 = draußen.
var hurt := Vector4.ZERO
var _skins: Array[ShaderMaterial] = []
var _labels: Array[Label3D] = []
var _shown := ""


func setup(owner_car: Node3D) -> void:
	car = owner_car
	name = "Glas"


func tier(pane: int) -> int:
	return clampi(Parts.level_of(car.installed_parts.get(&"windshield" if pane==FRONT else &"windows",&"windshield")),1,5)


func broken(pane: int) -> bool:
	return pane<0 or hurt[pane]>=0.999


## Wo die Linie zuletzt durch eine Scheibe ging, siehe pane_for().
var entry_point := Vector3.ZERO


## Durch welche Scheibe geht die Linie? -1: keine (Blech, Dach oder daneben).
func pane_for(from: Vector3, to: Vector3) -> int:
	var cabin: AABB = car.cabin_box()
	var start: Vector3 = car.to_local(from)
	var end: Vector3 = car.to_local(to)
	if cabin.has_point(start):
		if cabin.has_point(end):
			return -1
		var swap := start
		start = end
		end = swap
	var entry: Variant = cabin.intersects_segment(start,end)
	if entry==null:
		return -1
	var at: Vector3 = entry
	entry_point = car.to_global(at)
	if at.y<=cabin.position.y+0.035 or at.y>=cabin.end.y-0.045:
		return -1
	var gaps := [absf(at.z-cabin.position.z),absf(at.z-cabin.end.z),absf(at.x-cabin.position.x),absf(at.x-cabin.end.x)]
	return gaps.find(gaps.min())


## Hält die Scheibe diese Linie auf? Stufe 1 lässt Kugeln durch und geht dabei kaputt.
func blocks(from: Vector3, to: Vector3) -> bool:
	var pane := pane_for(from,to)
	return pane>=0 and not broken(pane) and tier(pane)>1


## Eine Kugel trifft diese Scheibe (Host).
func damage(pane: int, weapon: StringName) -> void:
	if broken(pane) or car.wrecked:
		return
	var holds: float = HOLDS[tier(pane)-1]
	var force: float = FORCE.get(preload("res://weapon_catalog.gd").weapon(weapon).style,1.0)
	var next := hurt
	# Stufe 5 bekommt nur Kratzer.
	next[pane] = minf(0.35,hurt[pane]+0.05) if is_inf(holds) else minf(1.0,hurt[pane]+force/holds)
	_share(next)


## Explosion: strength 0 bis 1. Panzerglas übersteht alles bis auf Volltreffer.
func blast(strength: float) -> void:
	var next := hurt
	for pane in 4:
		var guard := float(tier(pane)-1)*0.2
		if strength>guard:
			next[pane] = 1.0 if strength-guard>0.12 else maxf(next[pane],0.6)
	_share(next)


func repair(panes: Array) -> void:
	var next := hurt
	for pane in panes:
		next[pane] = 0.0
	_share(next)


func _share(next: Vector4) -> void:
	if next==hurt:
		return
	set_hurt(next)
	if not multiplayer.get_peers().is_empty():
		_receive.rpc(next)


@rpc("authority","call_remote","reliable")
func _receive(next: Vector4) -> void:
	set_hurt(next)


func set_hurt(next: Vector4) -> void:
	for pane in 4:
		if next[pane]>=0.999 and hurt[pane]<0.999 and is_inside_tree():
			Sounds.play_at(car,&"glass",car.to_global(Vector3(0,1.3,0)),30.0,-6.0)
	hurt = next
	refresh()


func _panes() -> Array:
	var whole := car.get_node_or_null("CivilianGlass")
	if whole:
		return [[whole,-1]]
	var found := []
	for mesh in car.get_children():
		if mesh is MeshInstance3D and car.paint_zone(mesh)==preload("res://paint_kit.gd").Zone.GLASS:
			found.append([mesh,(FRONT if mesh.position.z<0.0 else REAR) if absf(mesh.position.x)<0.4 else LEFT if mesh.position.x<0.0 else RIGHT])
	return found


## Eigenes Material erst, wenn etwas kaputt ist. Heile Autos teilen sich weiter eines.
func refresh() -> void:
	if not is_instance_valid(car):
		return
	var stamp := str([hurt,tier(FRONT),tier(LEFT),car.paint_job.get(16),car.wrecked])
	if stamp==_shown:
		return
	_shown = stamp
	if hurt!=Vector4.ZERO:
		for row in _panes():
			var mesh: MeshInstance3D = row[0]
			var skin := mesh.material_override as ShaderMaterial
			if not skin or skin.shader!=SHADER:
				var before := mesh.material_override as BaseMaterial3D
				skin = ShaderMaterial.new()
				skin.shader = SHADER
				if before:
					mesh.set_meta("glass_before",before)
					skin.set_meta("zone",before.get_meta("zone",-1))
					skin.set_shader_parameter("tint",Color(before.albedo_color,maxf(before.albedo_color.a,0.22)))
				skin.set_shader_parameter("pane",row[1])
				mesh.material_override = skin
			skin.set_shader_parameter("state",hurt)
	else:
		for row in _panes():
			if row[0].material_override is ShaderMaterial and row[0].has_meta("glass_before"):
				row[0].material_override = row[0].get_meta("glass_before")
	for label in _labels:
		label.queue_free()
	_labels.clear()
	for pane in 4:
		if tier(pane)>1 and not broken(pane) and not car.wrecked:
			_mark(pane)


## Kleines Schild „L4“ unten links, von außen gesehen.
func _mark(pane: int) -> void:
	var out: Vector3 = [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT][pane]
	var left := out.cross(Vector3.UP)
	var spot := Vector3.INF
	var normal := out
	var cabin: AABB = car.cabin_box()
	var whole := car.get_node_or_null("CivilianGlass") as MeshInstance3D
	if whole:
		var mesh := whole.mesh.generate_triangle_mesh()
		for down in [0.16,0.21,0.27,0.34]:
			for off in [0.56,0.46,0.36]:
				var from: Vector3 = Vector3(0,cabin.position.y+down,cabin.get_center().z*float(pane>=2))+left*off*(1.0 if pane<2 else 0.8)+out*4.0
				var hit := mesh.intersect_ray(from,-out)
				if not hit.is_empty() and hit.position.dot(out)>0.2:
					spot = hit.position
					normal = hit.normal if hit.normal.dot(out)>0 else -hit.normal
					break
			if spot.is_finite():
				break
	else:
		spot = Vector3(-0.60,1.19,-0.72) if pane==FRONT else Vector3(0.60,1.19,1.30) if pane==REAR else Vector3(-0.78,1.24,0.60) if pane==LEFT else Vector3(0.78,1.24,1.10)
	if not spot.is_finite():
		return
	var label := Label3D.new()
	label.text = "L%d" % tier(pane)
	label.font_size = 40
	label.pixel_size = 0.0023
	label.outline_size = 12
	label.modulate = preload("res://weapon_catalog.gd").rarity_color(tier(pane))
	label.visibility_range_end = 14.0
	add_child(label)
	var up := (Vector3.UP-normal*normal.y).normalized()
	label.transform = Transform3D(Basis(up.cross(normal),up,normal),spot+normal*0.012)
	_labels.append(label)
