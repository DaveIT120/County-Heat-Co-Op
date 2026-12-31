extends SceneTree
## Waffen aus der Anlage: aufheben und ohne Maske schießen, wie im Spiel mit gefüllter und leerer Aufsatzliste.
const Catalog := preload("res://weapon_catalog.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what); failures += int(not ok)
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	# Braucht --fixed-fps 60
	RenderingServer.render_loop_enabled = false; seed(5); var w = load("res://world.tscn").instantiate(); root.add_child(w); current_scene = w; w._start_solo("Test"); w.in_game = true; w._show_panel(null); await frames(30)
	var p = w.players.get_node("1"); p.map_movement = true; var f = w.facility; check(not w.crime.can_fire(1,p.global_position),"in der Stadt nur mit Maske"); f.start_run(77); f._events.clear(); f.crew.clear()
	var site = f.plan(1); f._place(p,1,site.place(site.spots.spawn[0])+Vector3.UP*0.95,0.0); await frames(40); f.crew.clear(); p.health = 100; p.input_enabled = true; check(w.crime.can_fire(1,p.global_position) and not w.crime.masked(1),"in der Anlage ohne Maske")
	for id: StringName in Catalog.WEAPONS:
		if Catalog.weapon(id).mounted or Catalog.weapon(id).style in [&"launcher",&"flamethrower"] or Catalog.SPIN_UP.has(id): continue
		for parts: Dictionary in [{},Catalog.factory_parts(id)]:
			for index in range(p.gear.inventory.slots.size()-1,-1,-1): p.gear.remove_for_transfer(index)
			f.drop(id,p.global_position,{"loaded":4,"parts":parts.duplicate()}); await frames(15)
			var near: Array = w.field_site._pickups.keys().filter(func(k): return w.field_site._pickups[k].item==id and w.field_site._pickups[k].global_position.distance_to(p.global_position)<4.0)
			if near.is_empty(): check(false,"%s liegt nicht da" % id); continue
			w.field_site._take_physical(near[0],p.gear); await frames(20); p.gear.equip_weapon(id)
			for i in 200:
				await frames(1)
				if p.gear.equipped and p.gear.rig.action==&"": break
			await frames(20); var had: int = p.gear.loaded; p.gear._fire_delay = 0.0; p.gear._fire_pressed = true; await frames(6)
			if not (p.gear.weapon_id==id and had>0 and p.gear.loaded<had): check(false,"%s: %d → %d, %s" % [id,had,p.gear.loaded,p.gear._message])
			if w.field_site._pickups.has(near[0]): w.field_site._forget_pickup(near[0])
	check(failures==0,"alle gefundenen Waffen schießen"); check(w.crime.wanted(1)==0,"keine Fahndung")
	f.crew.clear(); await frames(3); var mark: Dictionary = f.crew.prisoner(1,p.global_position+Vector3(0,-0.9,-1.6),"angst"); await frames(3); mark.actor.set_physics_process(false); var life: float = mark.actor.health; var eye: Vector3 = p.global_position+Vector3.UP*0.6; w.field_site._last_shot.clear(); w.field_site._resolve_shot(1,eye,eye.direction_to(mark.actor.global_position+Vector3.UP*1.1),&"pistol",0.0); await frames(5); check(mark.actor.health<life,"Schuss trifft (%d → %d)" % [life,mark.actor.health]); check(w.crime.wanted(1)==0,"auch dann keine Fahndung")
	print("failures: ",failures); quit(failures)
