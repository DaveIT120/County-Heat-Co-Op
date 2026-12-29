extends RefCounted

const Props := preload("res://prop_mesh.gd")
const Outfits := preload("res://outfit_catalog.gd")
const HAWAII := "#24776c"


static func floral_print(root: Node3D, depth := 0.132) -> void:
	var coral := Props.material("#e98051")
	var cream := Props.material("#f7d593")
	var leaf := Props.material("#94b586")
	for side in [-1, 1]:
		for spot in [Vector2(-0.104, 0.30), Vector2(0.048, 0.26), Vector2(0.112, 0.15), Vector2(-0.074, 0.09)]:
			var z: float = side * depth
			var flower := Props.pivot(root, Vector3(spot.x, spot.y, z))
			for petal in range(5):
				var angle := TAU * float(petal) / 5.0
				var oval := Props.ellipsoid(flower, Vector3(0.014, 0.008, 0.0025), Vector3(cos(angle) * 0.014, sin(angle) * 0.014, 0), coral)
				oval.rotation.z = angle
			Props.ellipsoid(flower, Vector3(0.009, 0.009, 0.003), Vector3(0, 0, side * 0.002), cream)
			var sprig := Props.ellipsoid(flower, Vector3(0.018, 0.007, 0.002), Vector3(0.030, -0.024, 0), leaf)
			sprig.rotation.z = -0.58


static func gloves(root: Node3D, id: StringName) -> void:
	var cloth := Props.material(Outfits.item(id).color)
	var hem := Props.material(Color(Outfits.item(id).color).darkened(0.3).to_html(false))
	for side in [-1, 1]:
		var pair := Props.pivot(root, Vector3(side * 0.058, 0, 0))
		pair.rotation.y = side * 0.13
		Props.box(pair, Vector3(0.082, 0.028, 0.085), Vector3.ZERO, cloth)
		Props.box(pair, Vector3(0.074, 0.024, 0.062), Vector3(0, 0, -0.070), cloth)
		Props.box(pair, Vector3(0.026, 0.024, 0.055), Vector3(-side * 0.050, 0, -0.012), cloth).rotation.y = side * 0.45
		Props.box(pair, Vector3(0.076, 0.032, 0.036), Vector3(0, 0, 0.058), hem)


## Maske vor dem Gesicht, um die Mitte des Mundtuchs gebaut. Liefert den Stoff des Tuchs; &"" ist die normale.
static func mask(root: Node3D, id: StringName, dyes := {}) -> Material:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	var look := Outfits.item(id)
	var cloth := Props.material(Outfits.color(id,dyes,"#25292d").to_html(false))
	if look.get("full",false):
		var hole := Props.material("#15181a")
		var shade := Props.material(Outfits.color(id,dyes).darkened(0.16).to_html(false))
		Props.box(root, Vector3(0.232, 0.222, 0.022), Vector3(0, 0.070, -0.036), cloth)
		Props.box(root, Vector3(0.036, 0.068, 0.018), Vector3(0, 0.062, -0.052), shade)
		for side in [-1, 1]:
			Props.box(root, Vector3(0.056, 0.026, 0.006), Vector3(side * 0.053, 0.104, -0.047), hole)
			Props.box(root, Vector3(0.060, 0.012, 0.010), Vector3(side * 0.053, 0.130, -0.049), shade)
			Props.box(root, Vector3(0.014, 0.034, 0.170), Vector3(side * 0.119, 0.070, 0.045), hole)
		Props.box(root, Vector3(0.082, 0.010, 0.006), Vector3(0, 0.000, -0.047), hole)
	return cloth


static func glasses(root: Node3D, id: StringName = &"sunglasses", dyes := {}) -> void:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	var form: StringName = Outfits.item(id).get("form",&"")
	if form==&"dive":
		var rubber := Props.material(Outfits.color(id,dyes).to_html(false))
		var pane := Props.material("#9fd6e2",0.4,0.1)
		var strap := Props.material("#1a1d20")
		Props.box(root,Vector3(0.196,0.094,0.040),Vector3(0,0,-0.006),rubber)
		Props.box(root,Vector3(0.172,0.070,0.012),Vector3(0,0.002,-0.024),strap)
		for side in [-1,1]:
			Props.box(root,Vector3(0.078,0.058,0.010),Vector3(side*0.042,0.002,-0.028),pane)
			Props.box(root,Vector3(0.012,0.030,0.235),Vector3(side*0.120,0.004,0.105),strap)
		Props.box(root,Vector3(0.044,0.040,0.040),Vector3(0,-0.036,-0.022),rubber)
		return
	if form!=&"":
		var tint := Outfits.color(id,dyes)
		var rim := Props.material(tint.to_html(false),0.65 if form==&"aviator" else 0.1,0.35)
		var dark := Props.material("#3a2a18" if form==&"aviator" else "#ff9cc4" if form==&"heart" else "#8fb0b8",0.3,0.15)
		for side in [-1,1]:
			var at := Vector3(side*0.051,-0.004 if form==&"aviator" else 0.0,0)
			if form==&"heart":
				for lobe in [-1,1]:
					var top := Props.cylinder(root,0.022,0.012,at+Vector3(lobe*0.017,0.010,0),rim)
					top.rotation.x = PI*0.5
				var tip := Props.box(root,Vector3(0.041,0.041,0.012),at+Vector3(0,-0.004,0),rim)
				tip.rotation.z = PI*0.25
				Props.box(root,Vector3(0.024,0.022,0.004),at+Vector3(0,0.002,-0.007),dark)
			else:
				var ring := Props.cylinder(root,0.040 if form==&"round" else 0.041,0.010,at,rim)
				ring.rotation.x = PI*0.5
				var lens := Props.cylinder(root,0.034,0.012,at+Vector3(0,0,-0.002),dark)
				lens.rotation.x = PI*0.5
			Props.box(root,Vector3(0.007,0.007,0.115),Vector3(side*0.100,0.008,0.052),rim)
		Props.box(root,Vector3(0.028,0.007,0.012),Vector3(0,0.010,0),rim)
		return
	var frame := Props.material("#2c2524", 0.4)
	var lens := Props.material("#302b36", 0.45, 0.25)
	for side in [-1, 1]:
		Props.box(root, Vector3(0.082, 0.048, 0.011), Vector3(side * 0.051, 0, 0), frame)
		Props.box(root, Vector3(0.069, 0.035, 0.011), Vector3(side * 0.051, 0, -0.006), lens)
		Props.box(root, Vector3(0.009, 0.008, 0.115), Vector3(side * 0.103, 0.011, 0.052), frame)
	Props.box(root, Vector3(0.025, 0.008, 0.014), Vector3(0, 0.007, 0), frame)


## Kopfbedeckungen, Ursprung im Kopfgelenk (Scheitel bei y = 0,27).
static func hat(root: Node3D, id: StringName, dyes := {}) -> void:
	var tint := Outfits.color(id,dyes)
	var cloth := Props.material(tint.to_html(false))
	var dark := Props.material(tint.darkened(0.35).to_html(false))
	match Outfits.item(id).get("form",&""):
		&"cap":
			Props.box(root,Vector3(0.254,0.066,0.246),Vector3(0,0.288,0.004),cloth)
			Props.box(root,Vector3(0.214,0.030,0.206),Vector3(0,0.330,0.004),cloth)
			Props.box(root,Vector3(0.196,0.014,0.115),Vector3(0,0.262,-0.168),dark)
			Props.box(root,Vector3(0.060,0.036,0.006),Vector3(0,0.292,-0.121),Props.material("#efece4"))
		&"beanie":
			Props.box(root,Vector3(0.262,0.050,0.254),Vector3(0,0.258,0.004),dark)
			Props.box(root,Vector3(0.246,0.066,0.238),Vector3(0,0.304,0.006),cloth)
			Props.box(root,Vector3(0.180,0.030,0.172),Vector3(0,0.348,0.006),cloth)
		&"old_beanie":
			# Ausgeleiert: hängt hinten durch, mit Loch und Flicken
			Props.box(root,Vector3(0.264,0.046,0.256),Vector3(0,0.250,0.004),dark)
			Props.box(root,Vector3(0.250,0.070,0.242),Vector3(0,0.300,0.010),cloth)
			Props.box(root,Vector3(0.200,0.040,0.190),Vector3(0.012,0.346,0.030),cloth)
			Props.box(root,Vector3(0.150,0.050,0.110),Vector3(0.022,0.326,0.120),dark).rotation.x = 0.5
			Props.box(root,Vector3(0.052,0.046,0.006),Vector3(-0.070,0.300,-0.113),Props.material("#7d4a3a")).rotation.z = 0.2
			Props.box(root,Vector3(0.034,0.024,0.006),Vector3(0.062,0.312,-0.113),Props.material("#1d1712"))
		&"bucket":
			Props.taper(root,0.200,0.140,0.045,1.0,Vector3(0,0.262,0.004),dark)
			Props.taper(root,0.140,0.112,0.090,1.0,Vector3(0,0.322,0.004),cloth)
		&"cowboy":
			Props.box(root,Vector3(0.300,0.014,0.390),Vector3(0,0.270,0),cloth)
			for side in [-1,1]:
				Props.box(root,Vector3(0.075,0.014,0.330),Vector3(side*0.175,0.288,0),cloth).rotation.z = side*0.55
			Props.taper(root,0.128,0.104,0.120,1.0,Vector3(0,0.334,0.004),cloth)
			Props.cylinder(root,0.129,0.022,Vector3(0,0.288,0.004),dark)
		&"fedora":
			Props.cylinder(root,0.196,0.012,Vector3(0,0.270,0),cloth)
			Props.taper(root,0.130,0.108,0.105,1.0,Vector3(0,0.326,0.004),cloth)
			Props.cylinder(root,0.131,0.026,Vector3(0,0.290,0.004),Props.material("#8a2f34"))
		&"trophy":
			var worn := MeshInstance3D.new()
			worn.mesh = load("res://merchant_rig.gd").trophy(Outfits.item(id).boss)
			worn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			worn.set_meta("keep_live",true)
			root.add_child(worn)
			if Outfits.item(id).boss in [&"metzger",&"tornado"]:
				# Vollmasken sitzen über den Haaren.
				worn.scale = Vector3.ONE*1.12
				worn.position.y = -0.018
		&"crown":
			var gold := Props.material(tint.to_html(false),0.55,0.35)
			Props.cylinder(root,0.140,0.040,Vector3(0,0.278,0.004),gold)
			for i in 7:
				var angle := i*TAU/7.0
				var spike := Props.box(root,Vector3(0.046,0.060,0.010),Vector3(sin(angle)*0.134,0.318,cos(angle)*0.134+0.004),gold)
				spike.rotation.y = angle
				Props.ellipsoid(root,Vector3(0.018,0.018,0.018),Vector3(sin(angle)*0.136,0.352,cos(angle)*0.136+0.004),Props.material(["#c23b2e","#2563d9","#2f9e44"][i%3]))


## Armbanduhr. Ursprung in der Mitte des Handgelenks, das Zifferblatt zeigt nach +Y, der Arm liegt entlang Z.
## wide: Dicke des Arms (Breite, Höhe).
static func watch(root: Node3D, id: StringName, dyes := {}, wide := Vector2(0.112,0.116)) -> void:
	var data := Outfits.item(id)
	if data.is_empty():
		return
	var tint := Outfits.color(id,dyes)
	var metal: bool = data.strap!=&"rubber" or data.form==&"octagon"
	var case_skin := Props.material(tint.to_html(false),0.75 if metal else 0.1,0.28 if metal else 0.6)
	var band := case_skin if data.strap==&"metal" else Props.material("#3a2418" if data.strap==&"leather" else tint.darkened(0.15).to_html(false))
	var dial := Props.material(data.dial,0.1,0.35)
	var w := wide.x*0.5+0.004
	var h := wide.y*0.5+0.004
	for side in [-1,1]:
		Props.box(root,Vector3(0.007,h*2.0,0.026),Vector3(side*w,0,0),band)
		Props.box(root,Vector3(w*2.0,0.007,0.026),Vector3(0,side*h,0),band)
	if data.strap==&"metal":
		for i in 5:
			Props.box(root,Vector3(w*2.0+0.012,0.004,0.028),Vector3(0,-h*0.75+i*h*0.35,0),Props.material(tint.darkened(0.25).to_html(false),0.7,0.3))
	var top := h+0.007
	if data.form==&"square":
		Props.box(root,Vector3(0.046,0.014,0.044),Vector3(0,top,0),case_skin)
		Props.box(root,Vector3(0.034,0.004,0.026),Vector3(0,top+0.008,0),dial)
	else:
		var sides := 8 if data.form==&"octagon" else 20
		for layer in [[0.030,0.013,0.0,case_skin],[0.0265,0.004,0.008,Props.material(tint.darkened(0.30).to_html(false),0.6,0.3)],[0.0215,0.004,0.0095,dial]]:
			var disc := Props.cylinder(root,layer[0],layer[1],Vector3(0,top+float(layer[2]),0),layer[3])
			(disc.mesh as CylinderMesh).radial_segments = sides
	var ink := Props.material("#17181b" if Color(data.dial).get_luminance()>0.45 else "#f1ede2")
	Props.box(root,Vector3(0.0022,0.0025,0.017),Vector3(0,top+0.0125,-0.006),ink)
	Props.box(root,Vector3(0.012,0.0025,0.0022),Vector3(0.005,top+0.0125,0.0),ink)
	Props.box(root,Vector3(0.007,0.006,0.006),Vector3(0.033,top,0),case_skin)
	if int(data.rarity)==5 and data.strap==&"metal":
		var ice := Props.material("#f4fbff",0.2,0.05)
		for i in 12:
			var angle := i*TAU/12.0
			Props.box(root,Vector3(0.007,0.006,0.007),Vector3(sin(angle)*0.026,top+0.010,cos(angle)*0.026),ice)


## Was ein Oberteil über den Stoff hinaus hat: Kapuze, Kragen, Streifen, Karos.
static func shirt_extra(torso: Node3D, arms: Array, id: StringName, dyes := {}, forearms := [], skin: Material = null) -> Array[Node]:
	var made: Array[Node] = []
	var kind: StringName = Outfits.item(id).get("extra",&"")
	if kind==&"":
		return made
	var tint := Outfits.color(id,dyes)
	var dark := Props.material(tint.darkened(0.28).to_html(false))
	var light := Props.material("#ece8dc")
	var root := Props.pivot(torso,Vector3.ZERO)
	made.append(root)
	match kind:
		&"hood":
			Props.box(root,Vector3(0.250,0.105,0.085),Vector3(0,0.425,0.120),dark)
			Props.box(root,Vector3(0.200,0.060,0.060),Vector3(0,0.440,0.160),dark)
			Props.box(root,Vector3(0.230,0.100,0.014),Vector3(0,0.120,-0.136),dark)
			for side in [-1,1]:
				Props.box(root,Vector3(0.007,0.085,0.007),Vector3(side*0.030,0.365,-0.136),light)
		&"leather","denim":
			for side in [-1,1]:
				Props.box(root,Vector3(0.085,0.120,0.014),Vector3(side*0.075,0.360,-0.137),dark).rotation.z = side*0.35
				Props.box(root,Vector3(0.045,0.070,0.160),Vector3(side*0.100,0.435,0.020),dark)
				if kind==&"denim":
					Props.box(root,Vector3(0.080,0.075,0.010),Vector3(side*0.115,0.265,-0.134),dark)
			Props.box(root,Vector3(0.012,0.300,0.012),Vector3(0.018 if kind==&"leather" else 0.0,0.190,-0.136),Props.material("#b9bec2",0.7,0.3))
			Props.box(root,Vector3(0.448,0.040,0.266),Vector3(0,0.050,0),dark)
		&"track":
			Props.box(root,Vector3(0.012,0.360,0.012),Vector3(0,0.235,-0.134),light)
			Props.box(root,Vector3(0.150,0.050,0.150),Vector3(0,0.430,0.0),dark)
			for index in 2:
				var side := -1.0 if index==0 else 1.0
				for i in 3:
					made.append(Props.box(arms[index],Vector3(0.006,0.210,0.018),Vector3(side*0.079,-0.090,(i-1)*0.036),light))
		&"torn":
			var flesh := skin if skin else Props.material("#c98e69")
			var patch := Props.material("#7d4a3a")
			var thread := Props.material(tint.lightened(0.30).to_html(false))
			# Löcher, in denen die Haut zu sehen ist, mit losen Fäden darüber
			for hole in [[Vector3(0.105,0.315,-0.129),Vector3(0.088,0.062,0.006)],[Vector3(-0.110,0.110,-0.129),Vector3(0.070,0.088,0.006)],[Vector3(-0.070,0.260,0.129),Vector3(0.105,0.052,0.006)]]:
				var out := signf(hole[0].z)
				Props.box(root,hole[1]+Vector3(0.018,0.016,0),hole[0],dark)
				Props.box(root,hole[1],hole[0]+Vector3(0,0,out*0.0025),flesh)
				Props.box(root,Vector3(hole[1].x+0.012,0.005,0.006),hole[0]+Vector3(0,0.012,out*0.005),thread).rotation.z = 0.25
			# Aufgenähter Flicken
			Props.box(root,Vector3(0.080,0.075,0.007),Vector3(-0.115,0.335,-0.130),patch).rotation.z = 0.14
			for i in 4:
				Props.box(root,Vector3(0.006,0.020,0.008),Vector3(-0.142+i*0.018,0.300+i*0.0026,-0.133),thread)
			# Ausgefranster Saum
			for i in 9:
				for side in [-1,1]:
					var long: float = [0.030,0.055,0.018,0.042,0.066,0.024,0.048,0.016,0.038][i]
					Props.box(root,Vector3(0.034,long,0.010),Vector3(-0.196+i*0.049,0.032-long*0.5,side*0.124),dark if i%3==0 else Props.material(tint.to_html(false)))
			for index in forearms.size():
				var side := -1.0 if index==0 else 1.0
				# Ellbogen durchgescheuert
				made.append(Props.box(forearms[index],Vector3(0.066,0.060,0.010),Vector3(0,-0.030,0.057),flesh))
				for i in 3:
					made.append(Props.box(forearms[index],Vector3(0.024,0.018+0.010*((i+index)%3),0.012),Vector3(-0.036+i*0.036,-0.196,-0.058),dark))
				if index==1:
					made.append(Props.box(arms[index],Vector3(0.010,0.075,0.062),Vector3(side*0.070,-0.075,0),flesh))
		&"flannel":
			for i in 4:
				Props.box(root,Vector3(0.446,0.014,0.260),Vector3(0,0.080+i*0.095,0),dark)
				Props.box(root,Vector3(0.014,0.392,0.260),Vector3(-0.165+i*0.110,0.230,0),dark)
	return made


## Hosen mit Löchern an den Knien, Flicken und ausgefransten Beinen.
static func pants_extra(thighs: Array, shins: Array, id: StringName, dyes := {}, skin: Material = null) -> Array[Node]:
	var made: Array[Node] = []
	if Outfits.item(id).get("extra",&"")!=&"torn":
		return made
	var tint := Outfits.color(id,dyes)
	var flesh := skin if skin else Props.material("#c98e69")
	var dark := Props.material(tint.darkened(0.35).to_html(false))
	var thread := Props.material(tint.lightened(0.45).to_html(false))
	for index in 2:
		var side := -1.0 if index==0 else 1.0
		var thigh := Props.pivot(thighs[index],Vector3.ZERO)
		var shin := Props.pivot(shins[index],Vector3.ZERO)
		made.append(thigh)
		made.append(shin)
		Props.box(thigh,Vector3(0.108,0.070,0.008),Vector3(0,-0.292,-0.094),dark)
		Props.box(thigh,Vector3(0.092,0.056,0.008),Vector3(0,-0.292,-0.097),flesh)
		for i in 2:
			Props.box(thigh,Vector3(0.100,0.005,0.008),Vector3(0,-0.280-i*0.022,-0.100),thread).rotation.z = 0.08-i*0.13
		if index==0:
			Props.box(thigh,Vector3(0.066,0.080,0.008),Vector3(side*0.018,-0.150,-0.096),Props.material("#7a5a3a")).rotation.z = -0.12
		else:
			Props.box(thigh,Vector3(0.050,0.036,0.008),Vector3(side*0.016,-0.170,-0.097),flesh)
			Props.box(shin,Vector3(0.050,0.080,0.008),Vector3(0,-0.130,0.083),flesh)
		for i in 5:
			var long: float = [0.040,0.018,0.052,0.028,0.044][(i+index*2)%5]
			for way in [-1,1]:
				Props.box(shin,Vector3(0.024,long,0.012),Vector3(-0.050+i*0.025,-0.292-long*0.5,way*0.078),dark if i%2==0 else thread)
	return made


## Nackter Oberkörper: Brust, Bauchmuskeln, Bauchnabel.
static func bare_chest(torso: Node3D, skin: Color) -> Node3D:
	var root := Props.pivot(torso,Vector3.ZERO)
	var line := Props.material(skin.darkened(0.22).to_html(false))
	var full := Props.material(skin.lightened(0.05).to_html(false))
	for side in [-1,1]:
		Props.box(root,Vector3(0.165,0.100,0.020),Vector3(side*0.092,0.318,-0.128),full)
		Props.box(root,Vector3(0.160,0.007,0.022),Vector3(side*0.092,0.266,-0.129),line)
		Props.box(root,Vector3(0.022,0.022,0.006),Vector3(side*0.105,0.300,-0.140),Props.material(skin.darkened(0.38).to_html(false)))
		Props.box(root,Vector3(0.110,0.090,0.012),Vector3(side*0.090,0.320,0.128),full)
	Props.box(root,Vector3(0.007,0.190,0.008),Vector3(0,0.155,-0.129),line)
	for i in 2:
		Props.box(root,Vector3(0.150,0.006,0.008),Vector3(0,0.215-i*0.055,-0.129),line)
	Props.box(root,Vector3(0.018,0.022,0.008),Vector3(0,0.095,-0.130),Props.material(skin.darkened(0.5).to_html(false)))
	Props.box(root,Vector3(0.007,0.260,0.008),Vector3(0,0.240,0.129),line)
	return root


## Boxershorts: das Einzige, was man immer trägt. style: Eintrag in county_profiles.gd BOXERS.
static func boxers(hips: Node3D, thighs: Array, style: int) -> Array[Node]:
	const Profiles := preload("res://county_profiles.gd")
	var look: Array = Profiles.BOXERS[clampi(style,0,Profiles.BOXERS.size()-1)]
	var cotton := Props.material(look[1])
	var second := Props.material(look[2])
	var seat := Props.pivot(hips,Vector3.ZERO)
	var made: Array[Node] = [seat]
	Props.box(seat,Vector3(0.372,0.215,0.275),Vector3(0,-0.022,0),cotton)
	Props.box(seat,Vector3(0.380,0.034,0.283),Vector3(0,0.082,0),second)
	for i in 2:
		var leg := Props.pivot(thighs[i],Vector3.ZERO)
		made.append(leg)
		Props.box(leg,Vector3(0.180,0.165,0.222),Vector3(0,-0.075,0),cotton)
		Props.box(leg,Vector3(0.184,0.020,0.226),Vector3(0,-0.150,0),second)
	match look[3]:
		"heart":
			for i in 5:
				for way in [-1,1]:
					var at := Vector3(-0.130+i*0.065,0.030-(i%2)*0.055,way*0.139)
					Props.box(seat,Vector3(0.022,0.022,0.004),at,second).rotation.z = PI*0.25
					for side in [-1,1]:
						Props.box(seat,Vector3(0.016,0.013,0.004),at+Vector3(side*0.0085,0.0095,0),second)
		"dots":
			for i in 8:
				for way in [-1,1]:
					Props.box(seat,Vector3(0.022,0.022,0.004),Vector3(-0.150+i*0.043,0.040-(i%3)*0.045,way*0.139),second)
		"check":
			for i in 4:
				Props.box(seat,Vector3(0.012,0.180,0.279),Vector3(-0.135+i*0.09,-0.022,0),second)
			for i in 2:
				Props.box(seat,Vector3(0.376,0.012,0.279),Vector3(0,0.025-i*0.07,0),second)
		"stripes":
			for i in 6:
				Props.box(seat,Vector3(0.018,0.205,0.278),Vector3(-0.150+i*0.06,-0.025,0),second)
	return made


## Pressluftflaschen auf dem Rücken mit Gurten, Ventil und Schlauch.
static func _tanks(root: Node3D, id: StringName) -> void:
	var steel := Props.material(Outfits.item(id).color,0.35,0.35)
	var strap := Props.material("#23282b")
	var brass := Props.material("#b8bec2",0.7,0.3)
	var pair := id==&"air_tank_twin"
	Props.box(root,Vector3(0.27,0.33,0.030),Vector3(0,0.20,0.132),strap)
	for side in ([-1,1] if pair else [0]):
		var wide := 0.066 if pair else 0.082
		var at := Vector3(side*0.074,0.175,0.150+wide)
		Props.cylinder(root,wide,0.40,at,steel)
		Props.ellipsoid(root,Vector3(wide,0.052,wide),at+Vector3.UP*0.20,steel)
		Props.cylinder(root,wide+0.005,0.030,at-Vector3.UP*0.195,strap)
		for band in [-0.09,0.10]:
			Props.cylinder(root,wide+0.004,0.026,at+Vector3.UP*band,strap)
		Props.cylinder(root,0.019,0.050,at+Vector3.UP*0.265,brass)
	var top := Vector3(0,0.452,0.150+(0.066 if pair else 0.082))
	Props.box(root,Vector3(0.19 if pair else 0.062,0.028,0.034),top,brass)
	for side in [-1,1]:
		Props.box(root,Vector3(0.050,0.046,0.285),Vector3(side*0.118,0.368,0.005),strap)
		Props.box(root,Vector3(0.050,0.30,0.018),Vector3(side*0.118,0.225,-0.128),strap)
	Props.box(root,Vector3(0.36,0.040,0.018),Vector3(0,0.085,-0.128),strap)
	Props.box(root,Vector3(0.052,0.048,0.012),Vector3(0,0.085,-0.140),brass)
	# Schlauch über die rechte Schulter zum Mundstück auf der Brust
	var last := top+Vector3(0.05,0,0)
	for point: Vector3 in [Vector3(0.165,0.44,0.12),Vector3(0.175,0.415,-0.04),Vector3(0.150,0.33,-0.150),Vector3(0.075,0.285,-0.158)]:
		var piece := Props.cylinder(root,0.011,last.distance_to(point)+0.012,(last+point)*0.5,strap)
		piece.basis = Basis(Quaternion(Vector3.UP,(point-last).normalized()))
		last = point
	Props.box(root,Vector3(0.060,0.046,0.040),Vector3(0.058,0.284,-0.162),steel)


static func vest(root: Node3D, id: StringName) -> void:
	var data := Outfits.item(id)
	if data.has("air"):
		_tanks(root,id)
		return
	var cloth := Props.material(data.color)
	var webbing := Props.material("#292e2d")
	var edge := Props.material("#a29c82" if id == &"light_vest" else "#5c6969")
	var depth := 0.080 if id == &"heavy_vest" else 0.055
	Props.box(root, Vector3(0.39, 0.31, depth), Vector3(0, 0.20, -0.127), cloth)
	Props.box(root, Vector3(0.37, 0.28, depth), Vector3(0, 0.21, 0.125), cloth)
	for side in [-1, 1]:
		Props.box(root, Vector3(0.084, 0.055, 0.29), Vector3(side * 0.124, 0.367, 0), cloth)
		Props.box(root, Vector3(0.043, 0.11, 0.237), Vector3(side * 0.182, 0.14, 0), webbing)
		Props.box(root, Vector3(0.039, 0.066, 0.023), Vector3(side * 0.124, 0.31, -0.166), edge)
	if id != &"light_vest":
		for column in range(3):
			Props.box(root, Vector3(0.075, 0.092, 0.040), Vector3((column - 1) * 0.094, 0.149, -0.169), webbing)
	else:
		Props.box(root, Vector3(0.26, 0.018, 0.026), Vector3(0, 0.142, -0.163), edge)
