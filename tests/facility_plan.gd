extends SceneTree
## Grundriss der Anlage: 60 Würfe, jeder muss vollständig, erreichbar und wiederholbar sein. "-- show" druckt einen.
const Plan := preload("res://facility/plan.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func _initialize() -> void:
	var worst := 0; var closest := 999; var bad := []; var seen := {}; var count := {}; var sizes := {}
	for i in 200:
		var from := Time.get_ticks_usec(); var p := Plan.new(); p.roll(1000+i*13); worst = maxi(worst,Time.get_ticks_usec()-from)
		if p.spots.get("spawn",[]).is_empty() or p.cards.is_empty(): bad.append(i); continue
		seen[p.rooms[0]] = true; sizes[p.rooms.size()] = true
		for row in p.kinds: count[row.kind] = int(count.get(row.kind,0))+1
		var all := p.reach(5)
		if not ["manhole","gate","train"].any(func(key): return p.spots.has(key)): bad.append(["kein Ausgang",i])
		if p.spots.blocks.size()<3 or p.spots.spawn.size()<8: bad.append(["Trakte",i])
		var steps := p.walk_from(p.spots.blocks[0][0]); var nearest := 999
		for key in ["manhole","gate","train"]:
			if p.spots.has(key): nearest = mini(nearest,p.places(steps,p.spots[key]))
		closest = mini(closest,nearest)
		for key in ["manhole","gate","train","silo"]:
			if p.spots.has(key) and not Plan.near(all,p.spots[key]): bad.append([key,i])
		for card in p.cards:
			if not p.reach(int(card[1])-1).has(card[0]): bad.append(["karte",i,card])
		if i%5==0:
			var q := Plan.new(); q.roll(1000+i*13); if q.cells!=p.cells or q.scenes!=p.scenes or str(q.cards)!=str(p.cards): bad.append(["anders",i])
			var s := Plan.new(); s.roll_silo(i); var y := Plan.new(); y.roll_yard(i); var over := y.walk_from(y.spots.lift+Vector2i.RIGHT)
			if not over.has(y.spots.exit+Vector2i.LEFT): bad.append(["hof",i])
			if not s.walk_from(s.spots.lift+Vector2i.RIGHT).has(s.spots.warhead): bad.append(["silo",i])
	check(bad.is_empty(),"200 Grundrisse schaffbar %s" % str(bad.slice(0,8))); check(seen.size()>150 and sizes.size()>5,"jedes Mal anders (%d Lagen, %d Größen)" % [seen.size(),sizes.size()])
	check(closest>=15,"nächster Ausgang immer mindestens 15 Räume und Gänge weg (%d)" % closest)
	check(int(count.get("rat",0))<=24,"Ratsbunker sehr selten (%d von 200)" % int(count.get("rat",0))); check(count.values().filter(func(n): return n==200).size()<=1,"nur der Zellentrakt ist garantiert"); print("   ",count); print("   schlimmster Wurf ",worst/1000," ms")
	if "show" in OS.get_cmdline_user_args():
		var p := Plan.new(); p.roll(4711)
		for y in p.size.y:
			var row := ""
			for x in p.size.x:
				var c := Vector2i(x,y); row += "D" if p.door_at.has(c) else str(p.scenes[c])[0] if p.scenes.has(c) else [" ",".","~","o","v"][p.at(c)] if not p.holes.has(c) else "*"
			print(row)
	print("failures: ",failures); quit(failures)
