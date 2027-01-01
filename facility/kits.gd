extends RefCounted
## Zieht die Leute der Anlage an. Von der Figur des Spiels (crew_model.gd) bleiben Maße, Gesicht und Bewegung;
## Kleidung, Panzerung, Helme und Ausrüstung sind eigene Modelle aus tools/wardrobe (wardrobe.glb),
## kantig und in den Maßen der Spielfigur.
## Welche Teile und Farben eine Einheit trägt, steht in dossier.gd.
## Abzeichen: emblems.png, Zeichen aus dem SCP-Wiki (CC BY-SA 3.0).

const Dossier := preload("res://facility/dossier.gd")
const Wardrobe := preload("res://facility/wardrobe.gd")
const SHEET := preload("res://facility/emblems.png")
const CELLS := 10

## Reihenfolge der Materialplätze wie in tools/wardrobe/sculpt.py
const SLOTS := ["stoff","tasche","panzer","kante","metall","licht","glas","haut","haar","gummi","farbe","messing","weiss","leder","fleisch","knochen"]
const BASE := {"stoff":"#2b3036","tasche":"#33363a","panzer":"#1e2023","kante":"#2c2f33","metall":"#6a7178","licht":"#ffffff","glas":"#0a0d11","haut":"#c08a68","haar":"#2a1e16","gummi":"#16171a","farbe":"#7a2a20","messing":"#b98a3c","weiss":"#e9e8e3","leder":"#4b3322","fleisch":"#9a3230","knochen":"#d8ceb2"}

const FIT := {"schutz":{"torso":1.08,"hips":1.09,"arm":1.17,"hand":1.22,"leg":1.11,"shin":1.13},"robe":{"torso":1.07,"hips":1.18,"arm":1.15,"hand":1.55,"leg":1.0,"shin":1.0}}

const HATS := ["zylinder","hut","cowboyhut","uschanka","kappe","kochmuetze","krone"]

static var _pieces := {}
static var _cache := {}
static var _paints := {}
static var _print: StandardMaterial3D


static func emblem(index: int) -> AtlasTexture:
	var made := AtlasTexture.new()
	made.atlas = SHEET
	var cell := SHEET.get_width()/float(CELLS)
	made.region = Rect2(index%CELLS*cell,index/CELLS*cell,cell,cell)
	return made


## member: Zufallszahl der Person, auf allen Rechnern gleich. Bestimmt Gesicht, Haut und bei manchen Trupps die Ausrüstung.
static func dress(body: Node3D, title: String, member := 0) -> void:
	var row := Dossier.of(title)
	if not row.has("parts") or body._torso.has_node("Ausruestung"):
		return
	var parts: Array = row.parts
	if row.has("members"):
		parts = parts+row.members[posmod(member,row.members.size())]
	var key := "%s/%d" % [title,posmod(member,row.members.size()) if row.has("members") else 0]
	if not _cache.has(key):
		_cache[key] = _build(parts,int(row.emblem))
	var joints := {"torso":body._torso,"head":body._head,"hips":body._hips,"arm_l":body._arms[0],"arm_r":body._arms[1],"hand_l":body._forearms[0],"hand_r":body._forearms[1],"leg_l":body._thighs[0],"leg_r":body._thighs[1],"shin_l":body._shins[0],"shin_r":body._shins[1]}
	body.sculpted = true
	body._head.set_meta("kopf",true)
	# Wer sein Gesicht zeigt, behält den Kopf der Spielfigur.
	for joint: String in joints:
		if joint!="head" or "gesicht" not in parts:
			_vanish(joints[joint])
	var paint := _material(title,row,body._skin_material.albedo_color,body._hair_material.albedo_color)
	for joint: String in _cache[key]:
		var part := MeshInstance3D.new()
		part.name = "Ausruestung" if not joint.begins_with("zeichen_") else "Abzeichen"
		part.mesh = _cache[key][joint]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if body.npc_render else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		part.material_override = _badge() if joint.begins_with("zeichen_") else paint
		part.set_meta("kit",true)
		joints[joint.trim_prefix("zeichen_")].add_child(part)
	# Die Uniformen passen auf die normale Statur.
	for joint: Node3D in [body._torso,body._arms[0],body._arms[1]]:
		joint.scale = Vector3.ONE


## Die Klotzfigur bleibt für Treffer und Bewegung erhalten, wird aber nicht mehr gezeichnet.
static func _vanish(joint: Node3D) -> void:
	for child in joint.get_children():
		if child is GeometryInstance3D and not child.has_meta("kit"):
			child.layers = 0
		if child is Node3D and child.get_child_count()>0 and not child.has_meta("zeigt") and not child.has_meta("kopf"):
			_vanish(child)


static func _build(parts: Array, emblem_index: int) -> Dictionary:
	if _pieces.is_empty():
		var scene: Node = load("res://facility/wardrobe.glb").instantiate()
		for node in scene.find_children("*","MeshInstance3D",true,false):
			_pieces[str(node.name)] = node.mesh
		scene.free()
	var tools := {}
	var marks := {}
	# Über dicken Anzügen und Roben sitzt die Panzerung weiter außen.
	var bulk: Dictionary = FIT.schutz if "torso_schutz" in parts else FIT.robe if "torso_robe" in parts else {}
	for name: String in parts:
		if name=="gesicht":
			continue
		var joint: String = Wardrobe.JOINT[name]
		for side: String in (["_l","_r"] if joint in ["arm","hand","leg","shin"] else [""]):
			if joint=="hand" and name.begins_with("griff_") and side!=("_r" if name in ["griff_stab","griff_glut"] else "_l"):
				continue
			if not tools.has(joint+side):
				tools[joint+side] = SurfaceTool.new()
			var fit := Transform3D.IDENTITY
			if name.get_slice("_",0) in ["brust","schulter","unterarm","schenkel","knie","guertel"] and name not in ["brust_schutz","brust_schwer","brust_fleisch","brust_runen"]:
				var wide: float = bulk.get(joint,1.0)
				fit = Transform3D(Basis.from_scale(Vector3(wide,1,wide)),Vector3.ZERO)
			elif name.trim_prefix("kopf_") in HATS:
				fit = Transform3D(Basis.from_scale(Vector3(1.13,1,1.13)),Vector3(0,0.022,0))
			tools[joint+side].append_from(_pieces[name+side],0,fit)
		# Das äußerste Teil trägt das Abzeichen; ein Rucksack verdeckt das auf dem Rücken.
		if name.begins_with("ruecken_"):
			marks.erase("hinten")
		for mark: Array in Wardrobe.MARKS.get(name,[]):
			mark = mark.duplicate(true)
			var wide: float = bulk.get(joint,1.0) if name.begins_with("brust_") or name.begins_with("schulter_") else 1.0
			mark[1][0 if mark[0]=="arm" else 2] *= wide
			marks["arm" if mark[0]=="arm" else "vorn" if int(mark[3])<0 else "hinten"] = mark
	var made := {}
	for joint: String in tools:
		made[joint] = tools[joint].commit()
	if emblem_index>=0:
		for spot: String in marks:
			var mark: Array = marks[spot]
			var at := Vector3(mark[1][0],mark[1][1],mark[1][2])
			if spot=="arm":
				_stamp(made,"arm_r",emblem_index,at,float(mark[2]),PI*0.5)
				_stamp(made,"arm_l",emblem_index,at*Vector3(-1,1,1),float(mark[2]),-PI*0.5)
			else:
				_stamp(made,"torso",emblem_index,at,float(mark[2]),PI if spot=="vorn" else 0.0)
	return made


## Abzeichen als eigene Fläche; yaw 0 zeigt nach hinten (+z)
static func _stamp(made: Dictionary, joint: String, index: int, at: Vector3, size: float, yaw: float) -> void:
	var turn := Basis(Vector3.UP,yaw)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if made.has("zeichen_"+joint):
		st.append_from(made["zeichen_"+joint],0,Transform3D.IDENTITY)
	var base := 0 if not made.has("zeichen_"+joint) else 4
	for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
		st.set_normal(turn*Vector3.BACK)
		st.set_uv((Vector2(index%CELLS,index/CELLS)+corner)/CELLS)
		st.add_vertex(at+turn*Vector3((corner.x-0.5)*size,(0.5-corner.y)*size,0))
	for i: int in [0,1,2,0,2,3]:
		st.add_index(base+i)
	made["zeichen_"+joint] = st.commit()


static func _badge() -> StandardMaterial3D:
	if not _print:
		_print = StandardMaterial3D.new()
		_print.albedo_texture = SHEET
		_print.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_print.alpha_scissor_threshold = 0.5
		_print.roughness = 0.8
	return _print


static func _material(title: String, row: Dictionary, skin: Color, hair: Color) -> ShaderMaterial:
	var key := "%s/%s/%s" % [title,skin.to_html(false),hair.to_html(false)]
	if _paints.has(key):
		return _paints[key]
	var colors: Dictionary = BASE.merged({"haut":skin,"haar":hair},true).merged(row.get("colors",{}),true)
	var paint := PackedColorArray()
	for slot: String in SLOTS:
		paint.append(colors[slot] if colors[slot] is Color else Color(colors[slot]))
	var made := ShaderMaterial.new()
	made.shader = preload("res://facility/uniform.gdshader")
	made.set_shader_parameter("paint",paint)
	made.set_shader_parameter("weave",preload("res://facility/weave.png"))
	made.set_shader_parameter("camo",float(row.get("camo",0.0)))
	made.set_shader_parameter("stripes",float(row.get("stripes",0.0)))
	_paints[key] = made
	return made
