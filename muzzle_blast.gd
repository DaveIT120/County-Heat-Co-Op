extends MultiMeshInstance3D
## Feuer, Funken und Pulverdampf an der Mündung. Nur für Spieler: einmal in der Bühne der Ich-Ansicht (Feuer),
## einmal in der Welt (Dampf, und das Feuer für alle, die einen von außen sehen). Alles in einem Zeichenaufruf.

const SHADER := preload("res://muzzle_blast.gdshader")
const MOST := 72
## Größe, Flammenlänge, Dampfwolken, Funken je Bauart
const STYLES := {
	&"pistol":[0.75,0.20,3,3], &"revolver":[1.15,0.30,5,6], &"smg":[0.95,0.24,2,3], &"bullpup":[1.15,0.32,3,3],
	&"carbine":[1.20,0.38,3,3], &"rifle":[1.30,0.42,3,4], &"belt":[1.40,0.48,3,5], &"mounted":[1.55,0.60,4,7],
	&"pump":[1.75,0.55,7,10], &"tube":[1.60,0.50,5,8], &"break":[1.95,0.62,9,12], &"lever":[1.20,0.36,6,5], &"bolt":[1.35,0.46,6,5],
	&"launcher":[2.60,0.70,14,14],
}

var _bits: Array[Dictionary] = []
var _skin: ShaderMaterial
var _light: OmniLight3D
var _heat := 0.0
var _wisp := 0.0


func _init() -> void:
	name = "MuzzleBlast"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	_skin = ShaderMaterial.new()
	_skin.shader = SHADER
	material_override = _skin
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE*-4000.0,Vector3.ONE*8000.0)
	hide()
	set_process(false)


func staged() -> void:
	_skin.set_shader_parameter("staged",true)


## Blitzlicht auf Wände und Boden, nur in der Welt.
func with_light() -> void:
	_light = OmniLight3D.new()
	_light.light_color = Color("#ffb45e")
	_light.omni_range = 7.5
	_light.shadow_enabled = false
	_light.hide()
	add_child(_light)


## at, way in dem Raum, in dem dieser Knoten sitzt. quiet: Schalldämpfer, kaum Feuer. fire/smoke: was gezeigt wird.
func burst(at: Vector3, way: Vector3, weapon: StringName, quiet: bool, fire := true, smoke := true, daylight := 1.0) -> void:
	var style: StringName = preload("res://weapon_catalog.gd").weapon(weapon).style
	if not STYLES.has(style):
		return
	var spec: Array = STYLES[style].duplicate()
	if weapon==&"deagle":
		spec = [1.65,0.42,7,9]
	elif weapon==&"glock_auto":
		spec = [0.85,0.26,2,3]
	elif weapon==&"anti_rifle":
		spec = [2.1,0.60,9,12]
	elif weapon==&"flare_pistol":
		spec = [1.3,0.30,8,16]
	_skin.set_shader_parameter("daylight",daylight)
	var size: float = spec[0]
	way = way.normalized()
	var across := way.cross(Vector3.UP if absf(way.y)<0.95 else Vector3.RIGHT).normalized()
	var up := across.cross(way).normalized()
	if fire and not quiet:
		_add({"kind":0.0,"at":at+way*0.03*size,"size":0.30*size*randf_range(0.85,1.15),"life":0.055,"power":1.0})
		var reach: float = float(spec[1])*randf_range(0.80,1.20)
		var turn := randf()*PI
		for i in 3:
			var side := across.rotated(way,turn+i*PI/3.0)
			_add({"kind":1.0,"basis":Basis(side*0.13*size,way*reach,side.cross(way)),"at":at+way*reach*0.5,"life":0.060,"power":0.9})
		if style in [&"pump",&"tube",&"break",&"bolt",&"mounted",&"revolver"] or weapon==&"deagle":
			# Seitliche Stichflammen
			for i in 4:
				var out := (across.rotated(way,turn+i*PI*0.5)*0.75+way*0.45).normalized()
				var flat := out.cross(way).normalized()
				_add({"kind":1.0,"basis":Basis(flat*0.075*size,out*reach*0.45,flat.cross(out)),"at":at+out*reach*0.22,"life":0.050,"power":0.7})
		for i in int(spec[3]):
			var fly := (way+across*randf_range(-0.38,0.38)+up*randf_range(-0.30,0.42)).normalized()
			_add({"kind":2.0,"at":at,"move":fly*randf_range(3.0,8.0),"drag":4.0,"drop":3.5,"length":0.05*size,"life":randf_range(0.10,0.24),"power":1.0})
		if _light:
			_light.position = at+way*0.25
			_light.light_energy = 1.6+size*1.1
			_light.show()
	if smoke:
		var puffs := int(spec[2]) if not quiet else maxi(1,int(spec[2])/2)
		for i in puffs:
			var fly := way*randf_range(0.6,2.6)*(1.0 if not quiet else 0.5)+across*randf_range(-0.35,0.35)+up*randf_range(-0.10,0.40)
			_add({"kind":3.0,"at":at+way*randf_range(0.02,0.16)*size,"move":fly,"drag":5.0,"drop":-0.22,"size":0.07*size*randf_range(0.8,1.2),"grow":0.30*size*randf_range(0.8,1.3),
				"life":randf_range(0.55,1.15)*(0.8+size*0.3),"power":randf_range(0.30,0.46)*(0.6 if quiet else 1.0)})
		_heat = minf(_heat+0.16*size,1.6)
	if not visible:
		show()
	set_process(true)


## Nur das Licht auf der Umgebung (in der Ich-Ansicht ist das Feuer selbst in der Waffenbühne).
func flash(at: Vector3) -> void:
	_light.position = at
	_light.light_energy = 2.6
	_light.show()


## Nach mehreren Schüssen kräuselt sich noch Rauch aus dem Lauf.
func trail(at: Vector3) -> void:
	if _heat<0.55 or _wisp>0.0:
		return
	_wisp = 0.07
	_add({"kind":3.0,"at":at,"move":Vector3(randf_range(-0.04,0.04),0.20,randf_range(-0.04,0.04)),"drag":0.6,"drop":-0.10,"size":0.022,"grow":0.10,"life":0.9,"power":0.20*minf(1.0,_heat)})


func _add(bit: Dictionary) -> void:
	if _bits.size()>=MOST:
		_bits.pop_front()
	bit.age = 0.0
	bit.seed = randf()
	_bits.append(bit)


func _process(delta: float) -> void:
	_heat = maxf(0.0,_heat-delta*0.45)
	_wisp -= delta
	if _light and _light.visible:
		_light.light_energy -= delta*60.0
		if _light.light_energy<=0.0:
			_light.hide()
	var shown := 0
	for i in range(_bits.size()-1,-1,-1):
		var bit := _bits[i]
		bit.age += delta
		if bit.age>=bit.life:
			_bits.remove_at(i)
	for bit in _bits:
		var share: float = bit.age/bit.life
		if bit.has("move"):
			bit.move = (bit.move as Vector3)*exp(-float(bit.drag)*delta)+Vector3.DOWN*float(bit.drop)*delta
			bit.at += bit.move*delta
		var frame := Basis.IDENTITY
		if bit.has("basis"):
			frame = bit.basis
		elif bit.kind==2.0:
			var way: Vector3 = (bit.move as Vector3).normalized()
			var side := way.cross(Vector3(0.3,0.9,0.2)).normalized()
			frame = Basis(side*0.006,way*float(bit.length)*(1.0-share*0.5),side.cross(way))
		else:
			var size: float = bit.size+float(bit.get("grow",0.0))*(1.0-pow(1.0-share,2.2))
			frame = Basis.from_scale(Vector3.ONE*size)
		multimesh.set_instance_transform(shown,Transform3D(frame,bit.at))
		multimesh.set_instance_custom_data(shown,Color(bit.kind,bit.seed,share,bit.power))
		shown += 1
	multimesh.visible_instance_count = shown
	if shown==0 and _heat<=0.0 and not (_light and _light.visible):
		hide()
		set_process(false)
