extends Node3D
## Sammlerwaffen: Jeder Spieler sieht sein eigenes Exemplar, bis er es aufhebt und es damit in seiner
## Enzyklopädie freischaltet. Nichts davon geht übers Netz, der Mitspieler hat seins noch vor sich.

const Props := preload("res://prop_mesh.gd")
const Weapons := preload("res://weapon_models.gd")
const Catalog := preload("res://weapon_catalog.gd")
const Book := preload("res://encyclopedia.gd")
const Beam := preload("res://loot_beam.gd")
const BAR_COUNTER := Vector3(1.98,1.16,-2.86)

var world: Node3D
var _stands := {}
var _tick := 0.0


func setup(host: Node3D) -> void:
	world = host


func _process(delta: float) -> void:
	for stand: Node3D in _stands.values():
		if stand.visible:
			stand.get_child(0).rotation.y += delta*0.8
	_tick -= delta
	if _tick>0.0:
		return
	_tick = 0.4
	if not world.in_game:
		for stand: Node3D in _stands.values():
			_show(stand,false)
		return
	for id: StringName in Catalog.COLLECTORS:
		var at := Vector3.INF if Book.found(id) else spot(id)
		if at.is_finite():
			if not _stands.has(id):
				_stands[id] = _build(id)
			_stands[id].global_position = at
			_show(_stands[id],true)
		elif _stands.has(id):
			_show(_stands[id],false)


func _show(stand: Node3D, on: bool) -> void:
	stand.visible = on
	(stand.get_node("Greifen") as Area3D).collision_layer = 2 if on else 0


## Wo das Stück für diesen Spieler gerade liegt, INF = nirgends.
func spot(id: StringName) -> Vector3:
	var player := world.players.get_node_or_null(str(multiplayer.get_unique_id())) as CharacterBody3D
	if not player or id!=&"gold_revolvers" or not is_instance_valid(world.heist):
		return Vector3.INF
	var heist: Node3D = world.heist
	if heist.quest.boss_down and heist.quest.scene!="c8" and multiplayer.get_unique_id() in heist.crew and is_instance_valid(heist._key):
		# Neben Kranich, gleich neben dem Schlüssel.
		return heist._key.global_position+heist.building.global_basis*Vector3(-0.45,0.12,0.30)
	# Wer den Auftrag schon hinter sich hat, bekommt sie von Vesper: Sie liegen auf seiner Theke.
	if int(heist._save_data().get("completed_count",0))>0 and world.bar.contains(player.global_position):
		var room: Node3D = world.bar.rooms.rooms.get("A Bar-Hauptraum")
		if room:
			return room.to_global(BAR_COUNTER)
	return Vector3.INF


func _build(id: StringName) -> Node3D:
	var stand := Props.pivot(self,Vector3.ZERO)
	var turn := Props.pivot(stand,Vector3.ZERO)
	var model := Props.pivot(turn,Vector3(0,0.05,0.10))
	Weapons.build_set(model,id)
	var beam := Beam.new()
	stand.add_child(beam)
	beam.build(Catalog.rarity_color(Catalog.COLLECTOR))
	var glow := OmniLight3D.new()
	glow.light_color = Catalog.rarity_color(Catalog.COLLECTOR)
	glow.omni_range = 2.2
	glow.light_energy = 0.7
	stand.add_child(glow)
	var area := Props.area(stand,Vector3(0.75,0.65,0.75),Vector3.ZERO,StringName("collector_"+String(id)))
	area.name = "Greifen"
	return stand


func prompt(action: StringName) -> String:
	return "%s aufheben" % Catalog.item(StringName(String(action).trim_prefix("collector_"))).name


func take(action: StringName, gear: Node) -> void:
	var id := StringName(String(action).trim_prefix("collector_"))
	if Book.found(id) or not _stands.has(id) or not _stands[id].visible:
		return
	if gear.inventory.count(id)==0 and gear.receive_stack(id,1,{"parts":Catalog.factory_parts(id),"loaded":Catalog.weapon(id).capacity})==0:
		return
	Book.find(id)
	_show(_stands[id],false)
	gear.equip_weapon(id)
	preload("res://unlock_popup.gd").show_unlock(self,id,"Sammlerstück · in deiner Enzyklopädie freigeschaltet")
