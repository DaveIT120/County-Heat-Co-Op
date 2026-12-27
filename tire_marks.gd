extends Node3D
## Reifenrauch, Bremsspuren und Quietschen für alle Wagen, die gerade rutschen (field_car.gd, slip). Ein Mesh
## für alle Spuren, eines für allen Rauch: zusammen zwei Zeichenaufrufe, egal wie viele Autos driften.

const Sounds := preload("res://field_audio.gd")
const MARKS := 900
const PUFFS := 90
const MARK_LIFE := 26.0
const PUFF_LIFE := 1.1
const SIGHT := 90.0
const START := 0.13

var _marks := MultiMeshInstance3D.new()
var _smoke := MultiMeshInstance3D.new()
var _mark_age := PackedFloat32Array()
var _puffs: Array[Dictionary] = []
var _next_mark := 0
var _next_puff := 0
var _tracks := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _tick := 0.0
var _live := 0


func _ready() -> void:
	name = "TireMarks"
	var strip := PlaneMesh.new()
	strip.size = Vector2(1,1)
	_setup(_marks,strip,MARKS,_material("""shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
varying float fade;
void vertex() { fade = COLOR.a; }
void fragment() { ALBEDO = vec3(0.016,0.016,0.018); ALPHA = fade*(0.55+0.45*sin(UV.x*30.0))*smoothstep(0.0,0.18,UV.x)*smoothstep(1.0,0.82,UV.x); }"""))
	var card := QuadMesh.new()
	_setup(_smoke,card,PUFFS,_material("""shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
varying vec4 tint;
void vertex() {
	tint = COLOR;
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*size,INV_VIEW_MATRIX[1]*size,INV_VIEW_MATRIX[2]*size,MODEL_MATRIX[3]);
}
void fragment() {
	vec2 way = UV-0.5;
	float soft = 1.0-smoothstep(0.12,0.5,length(way)+0.05*sin(atan(way.y,way.x)*5.0+tint.r*40.0));
	ALBEDO = vec3(0.84+0.1*tint.g);
	ALPHA = soft*tint.a;
}"""))
	_mark_age.resize(MARKS)
	for i in PUFFS:
		_puffs.append({"age":PUFF_LIFE})
	for i in 2:
		var voice := AudioStreamPlayer3D.new()
		voice.stream = Sounds.track(&"tire_squeal")
		voice.bus = &"Effects"
		voice.unit_size = 5.0
		voice.max_distance = 70.0
		add_child(voice)
		_voices.append(voice)


func _material(code: String) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = code
	skin.render_priority = 5
	return skin


func _setup(node: MultiMeshInstance3D, mesh: Mesh, count: int, skin: Material) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = count
	for i in count:
		batch.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*0.001),Vector3(0,-900,0)))
		batch.set_instance_color(i,Color(0,0,0,0))
	node.multimesh = batch
	node.material_override = skin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ohne diese Grenzen rechnet Godot sie bei jeder Änderung neu aus.
	node.custom_aabb = AABB(Vector3(-2200,-1000,-2200),Vector3(4400,3000,4400))
	# Sonst hält sim_lod.gd das leere Mesh für ein Krümelchen und blendet es aus.
	node.visibility_range_end = 9000.0
	node.hide()
	add_child(node)


func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var loud: Array = []
	for car: Node3D in get_tree().get_nodes_in_group("county_vehicle"):
		var slide: Variant = car.get("slip")
		if slide==null or absf(slide)<START or absf(car.speed)<3.0 or not car.visible:
			if _tracks.has(car.get_instance_id()):
				_tracks.erase(car.get_instance_id())
			continue
		var gap := car.global_position.distance_to(camera.global_position)
		if gap>SIGHT:
			continue
		loud.append([gap,car])
		_lay(car,absf(slide),gap)
	loud.sort_custom(func(a,b): return a[0]<b[0])
	for i in _voices.size():
		var voice := _voices[i]
		if i<loud.size():
			var car: Node3D = loud[i][1]
			voice.global_position = car.global_position
			voice.pitch_scale = clampf(0.78+absf(car.speed)*0.013,0.7,1.25)
			voice.volume_db = lerpf(voice.volume_db,lerpf(-17.0,-5.0,smoothstep(START,0.6,absf(car.slip))),0.25)
			if not voice.playing:
				voice.volume_db = -30.0
				voice.play(randf())
		elif voice.playing:
			voice.volume_db -= delta*90.0
			if voice.volume_db< -42.0:
				voice.stop()
	_age(delta)


## Hinterräder: alle 40 cm ein Stück Spur, dazu Rauch.
func _lay(car: Node3D, slide: float, gap: float) -> void:
	var track: Dictionary = _tracks.get_or_add(car.get_instance_id(),{"at":[Vector3.INF,Vector3.INF],"puff":0.0})
	var strength := smoothstep(START,0.45,slide)
	for side in 2:
		var at := car.to_global(Vector3(-0.80 if side==0 else 0.80,0.0,1.28))
		var last: Vector3 = track.at[side]
		if not last.is_finite() or last.distance_squared_to(at)>9.0:
			track.at[side] = at
			continue
		var step := at-last
		var far := step.length()
		if far<0.40:
			continue
		track.at[side] = at
		var normal := car.global_basis.y
		var along := step/far
		var across := along.cross(normal).normalized()
		# Quer gestellte Räder malen breitere Streifen.
		var width := 0.20+0.16*sin(minf(slide,1.2))
		_marks.multimesh.set_instance_transform(_next_mark,Transform3D(Basis(across*width,normal,along*(far+0.05)),(at+last)*0.5+normal*0.028))
		_marks.multimesh.set_instance_color(_next_mark,Color(0,0,0,0.30+0.45*strength))
		_mark_age[_next_mark] = MARK_LIFE
		_next_mark = (_next_mark+1)%MARKS
		_live = mini(MARKS,_live+1)
	_marks.show()
	track.puff -= get_physics_process_delta_time()
	if track.puff<=0.0 and gap<60.0:
		track.puff = lerpf(0.11,0.035,strength)
		var side := -0.8 if randf()<0.5 else 0.8
		_puffs[_next_puff] = {"age":0.0,"at":car.to_global(Vector3(side,0.12,1.35)),"way":car.velocity*0.12+Vector3(randf_range(-0.5,0.5),randf_range(0.5,1.1),randf_range(-0.5,0.5)),
			"size":randf_range(0.5,0.8),"dense":0.26+0.34*strength,"seed":randf()}
		_next_puff = (_next_puff+1)%PUFFS
		_smoke.show()


func _age(delta: float) -> void:
	if _smoke.visible:
		var any := false
		for i in PUFFS:
			var puff := _puffs[i]
			if puff.age>=PUFF_LIFE:
				continue
			puff.age += delta
			any = true
			puff.at += puff.way*delta
			puff.way *= 1.0-delta*1.6
			var share: float = minf(1.0,puff.age/PUFF_LIFE)
			var size: float = puff.size*(1.0+share*3.2)
			_smoke.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*size),puff.at))
			_smoke.multimesh.set_instance_color(i,Color(puff.seed,share,0,puff.dense*smoothstep(0.0,0.12,share)*(1.0-share)))
		_smoke.visible = any
	if not _marks.visible:
		return
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.5
	var left := false
	for i in _live:
		if _mark_age[i]<=0.0:
			continue
		_mark_age[i] -= 0.5
		left = true
		if _mark_age[i]<6.0:
			var tint := _marks.multimesh.get_instance_color(i)
			tint.a = 0.0 if _mark_age[i]<=0.0 else minf(tint.a,_mark_age[i]/6.0*0.7)
			_marks.multimesh.set_instance_color(i,tint)
	_marks.visible = left
