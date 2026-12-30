extends RefCounted
## Farbe je Teil, Muster und Aufkleber auf Kleidung. Gespeichert wird das bei den Farben der Kleidung (player_gear.dyes)
## unter dem Namen des Stücks mit einem "+" dahinter, im Format von paint_kit.gd. Gezeichnet wird es als Überzug
## (coat.gdshader), das Material der Figur bleibt, wie es ist.

const Kit := preload("res://paint_kit.gd")
const Body := preload("res://crew_body_rig.gd")
const NAMES := {
	&"shirt":["Rumpf","Linker Ärmel","Rechter Ärmel","Kragen und Details"],
	&"pants":["Hüfte","Linkes Bein","Rechtes Bein","Flicken und Fransen"],
	&"shoes":["Linker Schuh","Rechter Schuh","Sohlen"],
	&"gloves":["Linker Handschuh","Rechter Handschuh"],
}
const MANY := 64


static func key(id: StringName) -> StringName:
	return StringName(String(id)+"+")


static func design(dyes: Dictionary, id: StringName) -> Dictionary:
	var job: Variant = dyes.get(key(id)) if id!=&"" else null
	return job if job is Dictionary else {}


static func piece_name(slot: StringName, index: int) -> String:
	return NAMES[slot][index] if NAMES.has(slot) else "Teil %d" % (index+1)


## Ruhelage der Gelenke merken, bevor sich die Figur zum ersten Mal bewegt.
static func remember(model: Node3D) -> void:
	var rests := {}
	for joint: Node3D in [model._torso,model._hips]+model._arms+model._forearms+model._thighs+model._shins:
		rests[joint] = Kit.rest_of(joint,model)
	model.set_meta("joint_rest",rests)


## Was an der Figur zu diesem Kleidungsstück gehört: {node, rest, places}. places: {Platz im Shader: Teil des Stücks};
## bei einzelnen Teilen (Hut, Uhr, Kragen) ist der Platz immer 0.
static func parts(model: Node3D, slot: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var rests: Dictionary = model.get_meta("joint_rest",{})
	if rests.is_empty():
		return result
	match slot:
		&"shirt":
			_skins(result,rests,model._torso,{Body.TOP:0,Body.TOP_DARK:0})
			_skins(result,rests,model._hips,{Body.TOP:0,Body.TOP_DARK:0})
			for i in 2:
				_skins(result,rests,model._arms[i],{Body.TOP:1+i,Body.TOP_DARK:1+i})
				_skins(result,rests,model._forearms[i],{Body.TOP:1+i,Body.TOP_DARK:1+i})
			for extra in model._shirt_extras+[model._lapels]:
				if is_instance_valid(extra) and extra.visible:
					var joint: Node = extra.get_parent()
					for part in ([extra] if extra is MeshInstance3D else Kit.pieces(extra)):
						if not _skin_shows(part,model):
							result.append({"node":part,"rest":rests.get(joint,Transform3D.IDENTITY)*Kit.rest_of(part,joint),"places":{0:3},"single":true})
		&"pants":
			_skins(result,rests,model._hips,{Body.PANTS:0,Body.SEAM:0})
			for i in 2:
				_skins(result,rests,model._thighs[i],{Body.PANTS:1+i,Body.SEAM:1+i})
				_skins(result,rests,model._shins[i],{Body.PANTS:1+i,Body.SEAM:1+i})
			for extra in model._pants_extras:
				if is_instance_valid(extra) and not extra.is_queued_for_deletion() and extra.visible:
					var joint: Node = extra.get_parent()
					for part in ([extra] if extra is MeshInstance3D else Kit.pieces(extra)):
						if not _skin_shows(part,model):
							result.append({"node":part,"rest":rests.get(joint,Transform3D.IDENTITY)*Kit.rest_of(part,joint),"places":{0:3},"single":true})
		&"shoes":
			for i in 2:
				_skins(result,rests,model._shins[i],{Body.SHOE:i,Body.SOLE:2})
		&"gloves":
			for i in 2:
				_skins(result,rests,model._forearms[i],{Body.GLOVE:i})
		_:
			var root := loose(model,slot)
			if slot==&"mask" and root and Kit.pieces(root).is_empty() and model._mask is MeshInstance3D:
				# Bandanas haben kein eigenes Modell, sie sind das Tuch vor dem Gesicht.
				result.append({"node":model._mask,"rest":Transform3D.IDENTITY,"places":{0:0},"single":true})
			elif root:
				var pieces := Kit.pieces(root)
				for index in pieces.size():
					result.append({"node":pieces[index],"rest":Kit.rest_of(pieces[index],root),"places":{0:index},"single":true})
	return result


## Haut, die durch ein Loch im Stoff schaut, wird nicht mitgefärbt.
static func _skin_shows(part: MeshInstance3D, model: Node3D) -> bool:
	return part.material_override==model._skin_material or part.has_meta("char_source") and part.get_meta("char_source")==model._skin_material


## Stücke mit eigenem Modell.
static func loose(model: Node3D, slot: StringName) -> Node3D:
	var root: Variant = null
	match slot:
		&"headwear": root = model._heist_hat if is_instance_valid(model._heist_hat) and model._heist_hat.visible else model._hat_root
		&"eyewear": root = model._glasses if model._glasses.visible else null
		&"mask": root = model._mask_design
		&"watch": root = model._watch_root
		&"vest": root = model._vest_mesh
	return root if is_instance_valid(root) else null


static func _skins(result: Array[Dictionary], rests: Dictionary, joint: Node3D, places: Dictionary) -> void:
	for child in joint.get_children():
		if child is MeshInstance3D and child.has_meta("keep_live") and String(child.name).begins_with("Blender_") and child.mesh:
			result.append({"node":child,"rest":rests[joint]*(child as Node3D).transform,"places":places,"single":false})


static func apply(model: Node3D, outfit: Dictionary, dyes: Dictionary) -> void:
	var any := false
	for slot: StringName in outfit:
		any = any or not design(dyes,outfit[slot]).is_empty()
	if not any and not model.has_meta("coated"):
		return
	# Ein Körperteil kann mehrere Stücke tragen (Schienbein: Hose und Schuh), also erst sammeln.
	var plan := {}
	for slot: StringName in outfit:
		var job := design(dyes,outfit[slot])
		if outfit[slot]==&"":
			continue
		for part in parts(model,slot):
			if not plan.has(part.node):
				plan[part.node] = {"looks":{},"prints":[],"rest":part.rest,"mode":0 if part.single else 1}
			if job.is_empty():
				continue
			var mask := 0
			for place: int in part.places:
				var piece: int = part.places[place]
				mask |= 1<<place
				if job.has(piece) or job.has(Kit.PATTERN+piece):
					plan[part.node].looks[place] = [job.get(piece),job.get(Kit.PATTERN+piece)]
			for print in Kit.stickers(job):
				plan[part.node].prints.append([job[print],mask])
	for node: MeshInstance3D in plan:
		var entry: Dictionary = plan[node]
		node.material_overlay = Kit.overlay(entry.looks,entry.prints,entry.rest,node.mesh.get_aabb(),entry.mode,Vector2(0.85,0.0)) if any else null
	if any:
		model.set_meta("coated",true)
	else:
		model.remove_meta("coated")


## Ärmel und Handschuh in der Ich-Ansicht. rests: Ruhelage der Gelenke der eigenen Figur.
static func sleeve(part: MeshInstance3D, job: Dictionary, piece: int, side: int, model: Node3D) -> void:
	if job.is_empty():
		part.material_overlay = null
		return
	var rests: Dictionary = model.get_meta("joint_rest",{})
	var elbow: Transform3D = rests.get(model._forearms[side],Transform3D.IDENTITY)
	# Die Box liegt längs ihrer z-Achse, der Unterarm der Figur hängt nach unten.
	var lay := Transform3D(Basis(Vector3.RIGHT,Vector3(0,0,-1),Vector3(0,0.21,0)),Vector3(0,-0.105,0))
	part.material_overlay = Kit.overlay({0:[job.get(piece),job.get(Kit.PATTERN+piece)]},Kit.stickers(job).map(func(print): return [job[print],1]),elbow*lay,part.mesh.get_aabb(),0,Vector2(0.85,0.0))


static func palm(part: MeshInstance3D, job: Dictionary, side: int, model: Node3D) -> void:
	if job.is_empty():
		part.material_overlay = null
		return
	var elbow: Transform3D = model.get_meta("joint_rest",{}).get(model._forearms[side],Transform3D.IDENTITY)
	var lay := Transform3D(Basis(Vector3.RIGHT,Vector3(0,0,-1),Vector3(0,1,0)),Vector3(0,-0.226,0))
	part.material_overlay = Kit.overlay({0:[job.get(side),job.get(Kit.PATTERN+side)]},Kit.stickers(job).map(func(print): return [job[print],1]),elbow*lay,part.mesh.get_aabb(),0,Vector2(0.85,0.0))


## Farben und Muster eines Spielers, wie sie übers Netz oder aus einem Spielstand kommen.
static func clean(dyes: Dictionary) -> Dictionary:
	const Outfits := preload("res://outfit_catalog.gd")
	var result := {}
	for id: Variant in dyes:
		var name := StringName(str(id))
		if String(name).ends_with("+"):
			var job := Kit.clean(dyes[id],MANY)
			if Outfits.ITEMS.has(StringName(String(name).trim_suffix("+"))) and not job.is_empty():
				result[name] = job
		elif Outfits.ITEMS.has(name) and Color.html_is_valid(str(dyes[id])):
			result[name] = str(dyes[id])
	return result
