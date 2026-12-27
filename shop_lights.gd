extends Node3D
## Ladenlicht am Tag. Nachts rechnet night_house.gdshader die Räume hell (county_lighting.gd, SHOPS), am Tag
## gab es drinnen nur Umgebungslicht. Zwölf Lampen wandern mit: Sie hängen immer in den zwei nächsten Läden und
## werden weich ein- und ausgeblendet, egal wie viele Läden die Stadt hat.

const LAMPS := 6
const NEAR := 13.0
const FAR := 25.0

var light: Node3D
var _shops: Array[Node3D] = []
var _slots := [{},{}]
var _wait := 0.0


func setup(owner_light: Node3D) -> void:
	light = owner_light
	for slot: Dictionary in _slots:
		slot.site = null
		slot.stamp = ""
		slot.power = 0.0
		slot.used = 0
		slot.lamps = []
		for i in LAMPS:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("#fff1dc")
			lamp.light_specular = 0.15
			lamp.omni_attenuation = 0.75
			lamp.light_energy = 0.0
			lamp.hide()
			add_child(lamp)
			slot.lamps.append(lamp)


func _gap(site: Node3D, at: Vector3) -> float:
	var local := site.to_local(at)
	return Vector3(maxf(absf(local.x)-site.footprint.x*0.5,0.0),maxf(absf(local.y-1.5)-4.0,0.0),maxf(absf(local.z)-site.footprint.y*0.5,0.0)).length()


func tick(view: Camera3D, night: float, delta: float) -> void:
	var at := view.global_position
	_wait -= delta
	if _wait<=0.0:
		_wait = 0.25
		_choose(at,night)
	for slot: Dictionary in _slots:
		var goal := 0.0
		if is_instance_valid(slot.site) and slot.wanted:
			goal = (1.0-smoothstep(NEAR,FAR,_gap(slot.site,at)))*(1.0-night)
		if is_equal_approx(slot.power,goal):
			continue
		slot.power = move_toward(slot.power,goal,delta*2.5)
		for i in slot.used:
			var lamp: OmniLight3D = slot.lamps[i]
			lamp.visible = slot.power>0.01
			lamp.light_energy = slot.power*float(lamp.get_meta("energy"))


func _choose(at: Vector3, night: float) -> void:
	if _shops.is_empty():
		for site in light.world.city.get_children():
			if light.is_shop(site):
				_shops.append(site)
	var near := []
	if night<0.98:
		for site in _shops:
			if is_instance_valid(site) and at.distance_squared_to(site.global_position)<70.0*70.0:
				var gap := _gap(site,at)
				if gap<FAR:
					near.append([gap,site])
		near.sort_custom(func(a,b): return a[0]<b[0])
	var chosen := near.slice(0,2).map(func(entry): return entry[1])
	for slot: Dictionary in _slots:
		slot.wanted = is_instance_valid(slot.site) and slot.site in chosen
		if slot.wanted:
			chosen.erase(slot.site)
			_hang(slot,slot.site)
	for slot: Dictionary in _slots:
		# Ein Platz wird erst neu vergeben, wenn sein Licht aus ist.
		if not slot.wanted and slot.power<=0.01 and not chosen.is_empty():
			slot.site = chosen.pop_front()
			slot.wanted = true
			_hang(slot,slot.site)


## Lampen auf die Räume im Erdgeschoss verteilen, große Räume bekommen mehrere.
func _hang(slot: Dictionary, site: Node3D) -> void:
	var stamp: String = light._floor_key(site,0)
	if slot.stamp==stamp:
		return
	slot.stamp = stamp
	var spots := []
	var half: Vector2 = site.footprint*0.5
	for room: Dictionary in light._floor_rooms(site,0):
		var rect: Rect2 = room.rect.intersection(Rect2(-half,half*2.0))
		if room.lit and rect.size.x>0.8 and rect.size.y>0.8:
			spots.append(rect)
	spots.sort_custom(func(a,b): return a.get_area()>b.get_area())
	spots = spots.slice(0,LAMPS)
	# Den jeweils größten Raum teilen, solange noch Lampen übrig sind.
	while spots.size()<LAMPS and not spots.is_empty() and spots[0].get_area()>40.0:
		var rect: Rect2 = spots.pop_front()
		if rect.size.x>rect.size.y:
			spots.append(Rect2(rect.position,Vector2(rect.size.x*0.5,rect.size.y)))
			spots.append(Rect2(rect.position+Vector2(rect.size.x*0.5,0),Vector2(rect.size.x*0.5,rect.size.y)))
		else:
			spots.append(Rect2(rect.position,Vector2(rect.size.x,rect.size.y*0.5)))
			spots.append(Rect2(rect.position+Vector2(0,rect.size.y*0.5),Vector2(rect.size.x,rect.size.y*0.5)))
		spots.sort_custom(func(a,b): return a.get_area()>b.get_area())
	slot.used = spots.size()
	for i in LAMPS:
		var lamp: OmniLight3D = slot.lamps[i]
		lamp.hide()
		if i<spots.size():
			var middle: Vector2 = spots[i].get_center()
			lamp.global_position = site.to_global(Vector3(middle.x,maxf(2.1,site.ground_height-0.75),middle.y))
			lamp.omni_range = clampf(spots[i].size.length()*0.5+site.ground_height,5.0,10.0)
			lamp.set_meta("energy",0.85)
	slot.power = 0.0
