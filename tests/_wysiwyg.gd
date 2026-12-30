extends SceneTree
const Coat := preload("res://crew_coat.gd")
const Outfits := preload("res://outfit_catalog.gd")
const Kit := preload("res://paint_kit.gd")
func _initialize() -> void: run.call_deferred()
func look(model: Node3D, slot: StringName) -> Array:
	var r := []
	for part in Coat.parts(model,slot):
		var o: ShaderMaterial = part.node.material_overlay
		var b: Color = part.node.material_override.albedo_color if part.node.material_override is StandardMaterial3D else Color.BLACK
		r.append([part.places,b,o.get_shader_parameter("coat") if o else null,o.get_shader_parameter("look") if o else null])
	return r
func run() -> void:
	var w: Node3D = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w
	w._start_solo("Test"); w.in_game = true; w._show_panel(null)
	for i in 60: await physics_frame
	var p: CharacterBody3D = w.players.get_node("1"); var bad := 0; var most := 0
	w.paint_view.styled.connect(func(id,base,job): p.gear.style(id,base,Kit.clean(job,64)))
	for id: StringName in Outfits.ITEMS:
		var it: Dictionary = Outfits.ITEMS[id]
		if it.has("old") or it.has("uniform"): continue
		for mode in 3:
			p.gear.outfit = {&"shirt":&"",&"pants":&"",&"shoes":&"",&"headwear":&"",&"eyewear":&"",&"mask":&"",&"gloves":&"",&"watch":&"",&"vest":&""}; p.gear.dyes = {}; p.gear.outfit[it.slot] = id; p.gear._outfit_changed()
			if it.slot==&"mask": p.model.set_masked(true)
			var v: Control = w.paint_view; v.open_cloth(id,p,0)
			most = maxi(most,v._keys.size())
			if v._keys.is_empty(): print("LEER ",id); break
			v.layer = 0; v.scope = 0 if mode==1 else 1; v.select(v._keys[mini(1,v._keys.size()-1)]); v.choose(Color("#101214"))
			if mode==2: v.layer = 1; v.choose_pattern(3)
			v._recolor(); var want := look(v._figure,it.slot); v._finish()
			var have := look(p.model,it.slot)
			if want!=have and bad<3:
				for m in [v._figure,p.model]:
					var rt: Node3D = Coat.loose(m,it.slot); if rt: print("TEILE ",Kit.pieces(rt).map(func(n): return [n.name,n.get_class(),n.mesh.get_class() if n.mesh else "-"]))
			if want!=have: bad += 1; print("FAIL ",id," ",mode," ",want.size()," ",have.size())
			v._clear()
	print("PASS fertig" if bad==0 else "FAIL %d" % bad," größte Teilezahl ",most); print("failures: ",bad); quit(bad)
