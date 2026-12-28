extends SceneTree
## Jede Zeile von Händlern, Bossen, Banden und Passanten hat eine Aufnahme.
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var bad := []
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voice/figuren/zeilen.json"))
	var need := {}
	var P: Dictionary = load("res://merchants.gd").PEOPLE
	for id in P:
		need[str(id)] = P[id].get("greet",[])+P[id].get("sale",[])+P[id].get("broke",[])+P[id].get("fear",[])
	var B: Dictionary = load("res://bosses.gd").PEOPLE
	for id in B: need[str(id)] = B[id].lines+B[id].cry
	var L: Script = load("res://gang_looks.gd")
	var lines := []
	for kind in L.TEMPERS:
		for temper in L.TEMPERS[kind]: lines += L.TEMPERS[kind][temper]
	for id in ["boss_1","boss_2","boss_3","boss_f"]: need[id] = lines
	for voice in need:
		for line in need[voice]:
			if not plan.get(voice,{}).has(line): bad.append([voice,line])
		if not ResourceLoader.exists("res://assets/voice/figuren/%s.ogg" % voice): bad.append(voice)
	print("PASS" if bad.is_empty() else "FAIL"," alle Zeilen haben eine Stimme ",bad)
	var count := 0
	for voice in plan:
		var stream: AudioStream = load("res://assets/voice/figuren/%s.ogg" % voice)
		for line in plan[voice]:
			count += 1
			if float(plan[voice][line][0])+float(plan[voice][line][1])>stream.get_length()+0.2 or float(plan[voice][line][1])<0.15: bad.append([voice,line,"Länge"])
	print("PASS" if bad.is_empty() else "FAIL"," Längen passen, %d Aufnahmen " % count,bad)
	var spot := Node3D.new(); root.add_child(spot)
	load("res://voice_bank.gd").speak(spot,"metzger",B[&"metzger"].lines[0])
	print("PASS" if spot.has_node("Stimme3D") else "FAIL"," spielt räumlich")
	print("failures ",bad.size())
	quit(bad.size())
