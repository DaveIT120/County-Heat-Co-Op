extends RefCounted
## Bauteile fürs eigene Grundstück: Katalog, Preise und wie jedes Teil als Mesh und Kollision aussieht. Reine Rechnung
## ohne Szenenbaum, läuft deshalb auch in Nebenfäden (plot_site.gd).
##
## Teil: {"k": Art, "at": Mitte unten (Grundstück), "yaw", "size": Vector3, "look": Oberfläche, "looks": {Seite: Oberfläche},
## "holes": [[Öffnung, x, y, breit, hoch, zu]], "stick": [[Motiv, Seite, u, v, Größe, Drehung]], "text", "open"}
## Oberfläche: [Material, Farbe, Muster, Musterfarbe, Größe]. Seiten: 0 vorn (+z), 1 hinten, 2 oben, 3 unten, 4 rechts, 5 links.

const LEVEL := 3.2
const SLAB := 0.2
const TILE := 10.0
## Drei Schachtstücke sind genau eine Etage hoch.
const DUCT := LEVEL/3.0
const MATERIALS := ["Glatt","Putz","Beton","Ziegel","Holz","Parkett","Fliesen","Marmor","Metall","Dachziegel","Gras","Erde","Kies","Teppich","Leuchtend","Pflaster"]
const GROUPS := ["Wände","Öffnungen","Böden","Tragwerk","Wege","Dach","Tore und Zäune","Garage","Lüftung","Licht","Garten","Formen"]
const SIDES := ["vorn","hinten","oben","unten","rechts","links"]
const MOST := 6000

## mode: line (ziehen), area (aufziehen), spot (hinstellen), hole (in eine Wand). turn: Maße, die das Mausrad ändert.
const KINDS := {
	"wall":{"name":"Wand","group":0,"mode":"line","size":Vector3(4,3.0,0.2),"low":Vector3(0.25,0.25,0.05),"high":Vector3(140,60,3),"price":22.0,"unit":"front","look":[1,"#e8e0cf",0,"#ffffff",1.0]},
	"glasswall":{"name":"Glaswand","group":0,"mode":"line","size":Vector3(4,3.0,0.12),"low":Vector3(0.5,0.5,0.05),"high":Vector3(140,60,0.5),"price":60.0,"unit":"front","look":[8,"#30383d",0,"#ffffff",1.0]},
	"halfwall":{"name":"Brüstung","group":0,"mode":"line","size":Vector3(4,1.1,0.2),"low":Vector3(0.25,0.25,0.05),"high":Vector3(140,3,3),"price":22.0,"unit":"front","look":[1,"#e8e0cf",0,"#ffffff",1.0]},
	"slab":{"name":"Boden / Decke","group":2,"mode":"area","size":Vector3(4,0.2,4),"low":Vector3(0.25,0.05,0.25),"high":Vector3(120,4,120),"price":18.0,"unit":"top","look":[4,"#a77b52",0,"#ffffff",1.0]},
	"slab_glass":{"name":"Glasboden","group":2,"mode":"area","size":Vector3(4,0.12,4),"low":Vector3(0.25,0.05,0.25),"high":Vector3(120,1,120),"price":70.0,"unit":"top","look":[8,"#30383d",0,"#ffffff",1.0]},
	"path":{"name":"Weg / Belag","group":2,"mode":"area","size":Vector3(4,0.05,4),"low":Vector3(0.25,0.03,0.25),"high":Vector3(120,0.3,120),"price":6.0,"unit":"top","look":[15,"#8d8a83",0,"#ffffff",1.0]},
	"pillar":{"name":"Säule rund","group":3,"mode":"spot","size":Vector3(0.45,3.0,0.45),"low":Vector3(0.1,0.25,0.1),"high":Vector3(6,60,6),"price":120.0,"unit":"tall","look":[7,"#e9e6de",0,"#ffffff",1.0]},
	"post":{"name":"Pfeiler eckig","group":3,"mode":"spot","size":Vector3(0.4,3.0,0.4),"low":Vector3(0.1,0.25,0.1),"high":Vector3(6,60,6),"price":100.0,"unit":"tall","look":[2,"#a9a9a4",0,"#ffffff",1.0]},
	"beam":{"name":"Balken","group":3,"mode":"line","size":Vector3(4,0.3,0.25),"low":Vector3(0.25,0.05,0.05),"high":Vector3(140,3,3),"price":25.0,"unit":"long","look":[4,"#7a5535",0,"#ffffff",1.0]},
	"stairs":{"name":"Treppe","group":4,"mode":"spot","size":Vector3(1.4,3.2,4.6),"low":Vector3(0.8,0.4,0.8),"high":Vector3(12,12.8,30),"price":900.0,"unit":"one","look":[2,"#b8b4aa",0,"#ffffff",1.0]},
	"ramp":{"name":"Rampe","group":4,"mode":"spot","size":Vector3(5.0,3.2,16.0),"low":Vector3(0.8,0.2,0.8),"high":Vector3(20,14,60),"price":1800.0,"unit":"one","look":[2,"#8e8e8a",0,"#ffffff",1.0]},
	"ladder":{"name":"Leiter","group":4,"mode":"spot","size":Vector3(0.6,3.2,0.12),"low":Vector3(0.4,1,0.12),"high":Vector3(1.2,60,0.12),"price":90.0,"unit":"tall","look":[8,"#6a7075",0,"#ffffff",1.0]},
	"elevator":{"name":"Aufzug","group":4,"mode":"spot","size":Vector3(2.4,6.4,2.4),"low":Vector3(2.0,6.4,2.0),"high":Vector3(8,192,8),"price":4000.0,"unit":"tall","look":[2,"#c9c6bd",0,"#ffffff",1.0]},
	"roof_gable":{"name":"Satteldach","group":5,"mode":"area","size":Vector3(8,2.8,8),"low":Vector3(1,0.3,1),"high":Vector3(120,30,120),"price":35.0,"unit":"top","look":[9,"#8a3b2c",0,"#ffffff",1.0]},
	"roof_shed":{"name":"Pultdach","group":5,"mode":"area","size":Vector3(8,1.6,8),"low":Vector3(1,0.2,1),"high":Vector3(120,30,120),"price":30.0,"unit":"top","look":[9,"#8a3b2c",0,"#ffffff",1.0]},
	"roof_hip":{"name":"Zeltdach","group":5,"mode":"area","size":Vector3(8,2.8,8),"low":Vector3(1,0.3,1),"high":Vector3(120,30,120),"price":38.0,"unit":"top","look":[9,"#4a5560",0,"#ffffff",1.0]},
	"fence":{"name":"Gitterzaun","group":6,"mode":"line","size":Vector3(4,2.2,0.08),"low":Vector3(0.5,0.6,0.05),"high":Vector3(140,6,0.3),"price":30.0,"unit":"long","look":[8,"#23282b",0,"#ffffff",1.0]},
	"planks":{"name":"Holzzaun","group":6,"mode":"line","size":Vector3(4,1.8,0.08),"low":Vector3(0.5,0.5,0.05),"high":Vector3(140,4,0.3),"price":18.0,"unit":"long","look":[4,"#8f6b46",0,"#ffffff",1.0]},
	"railing":{"name":"Geländer","group":6,"mode":"line","size":Vector3(4,1.05,0.06),"low":Vector3(0.5,0.5,0.04),"high":Vector3(140,2,0.2),"price":20.0,"unit":"long","look":[8,"#c6cbce",0,"#ffffff",1.0]},
	"gate":{"name":"Schiebetor","group":6,"mode":"spot","size":Vector3(6.0,2.2,0.12),"low":Vector3(2,1,0.08),"high":Vector3(14,5,0.4),"price":3500.0,"unit":"one","look":[8,"#23282b",0,"#ffffff",1.0]},
	"barrier":{"name":"Schranke","group":6,"mode":"spot","size":Vector3(5.0,1.0,0.3),"low":Vector3(3,0.8,0.3),"high":Vector3(9,1.4,0.3),"price":1200.0,"unit":"one","look":[0,"#f2f2ee",1,"#d02027",0.8]},
	"slot":{"name":"Stellplatz","group":7,"mode":"spot","size":Vector3(2.8,0.03,5.4),"low":Vector3(2.2,0.03,4.4),"high":Vector3(9,0.03,16),"price":400.0,"unit":"one","look":[0,"#f2efe4",0,"#ffffff",1.0]},
	"rollup":{"name":"Garagentor","group":7,"mode":"spot","size":Vector3(4.6,2.8,0.12),"low":Vector3(2,2,0.08),"high":Vector3(12,6,0.4),"price":2600.0,"unit":"one","look":[8,"#aab1b5",0,"#ffffff",1.0]},
	"duct":{"name":"Lüftungsschacht","group":8,"mode":"line","size":Vector3(DUCT,DUCT,DUCT),"low":Vector3(DUCT,DUCT,DUCT),"high":Vector3(DUCT,DUCT,DUCT),"price":110.0,"unit":"one","look":[8,"#9aa3a7",0,"#ffffff",1.0]},
	"lamp":{"name":"Deckenlicht","group":9,"mode":"spot","size":Vector3(1.0,0.08,0.3),"low":Vector3(0.15,0.04,0.15),"high":Vector3(4,1,4),"price":80.0,"unit":"one","look":[14,"#fff1d0",0,"#ffffff",1.0]},
	"neon":{"name":"Neonröhre","group":9,"mode":"line","size":Vector3(2,0.06,0.06),"low":Vector3(0.25,0.03,0.03),"high":Vector3(140,1,1),"price":30.0,"unit":"long","look":[14,"#ff2e88",0,"#ffffff",1.0]},
	"lantern":{"name":"Gartenlaterne","group":9,"mode":"spot","size":Vector3(0.3,3.0,0.3),"low":Vector3(0.2,0.6,0.2),"high":Vector3(0.8,9,0.8),"price":220.0,"unit":"one","look":[8,"#23282b",0,"#ffffff",1.0]},
	"pool":{"name":"Pool","group":10,"mode":"area","size":Vector3(8,2.0,4),"low":Vector3(2,1.4,2),"high":Vector3(60,6,60),"price":160.0,"unit":"top","look":[6,"#bfe4ea",0,"#ffffff",1.0]},
	"tree":{"name":"Baum","group":10,"mode":"spot","size":Vector3(4,7,4),"low":Vector3(1.5,2,1.5),"high":Vector3(12,20,12),"price":150.0,"unit":"one","look":[10,"#4c7a3f",0,"#ffffff",1.0]},
	"palm":{"name":"Palme","group":10,"mode":"spot","size":Vector3(4,8,4),"low":Vector3(2,3,2),"high":Vector3(8,16,8),"price":240.0,"unit":"one","look":[10,"#5e8f3c",0,"#ffffff",1.0]},
	"hedge":{"name":"Hecke","group":10,"mode":"line","size":Vector3(4,1.6,0.7),"low":Vector3(0.5,0.3,0.3),"high":Vector3(140,5,4),"price":14.0,"unit":"long","look":[10,"#3d6433",0,"#ffffff",1.0]},
	"bed":{"name":"Blumenbeet","group":10,"mode":"area","size":Vector3(3,0.35,1.5),"low":Vector3(0.5,0.1,0.5),"high":Vector3(40,1.5,40),"price":20.0,"unit":"top","look":[0,"#e0527a",0,"#ffffff",1.0]},
	"fountain":{"name":"Springbrunnen","group":10,"mode":"spot","size":Vector3(4,2.2,4),"low":Vector3(1.5,1,1.5),"high":Vector3(16,8,16),"price":4500.0,"unit":"one","look":[7,"#dcd8cc",0,"#ffffff",1.0]},
	"helipad":{"name":"Hubschrauberplatz","group":10,"mode":"spot","size":Vector3(14,0.12,14),"low":Vector3(10,0.05,10),"high":Vector3(30,2,30),"price":9000.0,"unit":"one","look":[2,"#5a6065",0,"#f2c230",1.0]},
	"sign":{"name":"Schild mit Text","group":10,"mode":"spot","size":Vector3(3,0.8,0.1),"low":Vector3(0.4,0.2,0.04),"high":Vector3(30,8,1),"price":300.0,"unit":"one","look":[0,"#1d2327",0,"#ffd23e",1.0]},
	"box":{"name":"Block","group":11,"mode":"spot","size":Vector3(1,1,1),"low":Vector3(0.05,0.05,0.05),"high":Vector3(60,60,60),"price":40.0,"unit":"bulk","look":[2,"#b0aca2",0,"#ffffff",1.0]},
	"drum":{"name":"Zylinder","group":11,"mode":"spot","size":Vector3(1,1,1),"low":Vector3(0.05,0.05,0.05),"high":Vector3(60,60,60),"price":40.0,"unit":"bulk","look":[2,"#b0aca2",0,"#ffffff",1.0]},
	"cone":{"name":"Kegel","group":11,"mode":"spot","size":Vector3(1,1.5,1),"low":Vector3(0.05,0.05,0.05),"high":Vector3(60,60,60),"price":30.0,"unit":"bulk","look":[2,"#b0aca2",0,"#ffffff",1.0]},
	"wedge":{"name":"Keil","group":11,"mode":"spot","size":Vector3(1,1,2),"low":Vector3(0.05,0.05,0.05),"high":Vector3(60,60,60),"price":30.0,"unit":"bulk","look":[2,"#b0aca2",0,"#ffffff",1.0]},
}
## Was in eine Wand kommt: breit, hoch, Unterkante. leaf: hat ein Türblatt.
const OPENINGS := {
	"window":{"name":"Fenster","size":Vector2(1.2,1.3),"sill":0.9,"price":180,"glass":true,"cross":true},
	"pane":{"name":"Panoramafenster","size":Vector2(3.0,2.5),"sill":0.2,"price":600,"glass":true},
	"slit":{"name":"Lichtband","size":Vector2(3.0,0.5),"sill":2.1,"price":260,"glass":true},
	"port":{"name":"Bullauge","size":Vector2(0.7,0.7),"sill":1.2,"price":160,"glass":true},
	"barred":{"name":"Fenster mit Gitter","size":Vector2(1.2,1.3),"sill":0.9,"price":320,"glass":true,"bars":true},
	"door":{"name":"Holztür","size":Vector2(1.0,2.1),"sill":0.0,"price":240,"leaf":"#a87350"},
	"door_steel":{"name":"Stahltür","size":Vector2(1.0,2.1),"sill":0.0,"price":900,"leaf":"#8a969c","tough":true},
	"door_glass":{"name":"Glastür","size":Vector2(1.1,2.2),"sill":0.0,"price":420,"leaf":"#9fc4cc"},
	"door_double":{"name":"Doppeltür","size":Vector2(2.0,2.3),"sill":0.0,"price":520,"leaf":"#9a6a48","pair":true},
	"arch":{"name":"Durchgang","size":Vector2(1.4,2.3),"sill":0.0,"price":60},
	"hole":{"name":"Loch","size":Vector2(1.0,1.0),"sill":1.0,"price":30},
}
const TREADS := 0.2


static func name_of(kind: String) -> String:
	return KINDS[kind].name if KINDS.has(kind) else OPENINGS[kind].name if OPENINGS.has(kind) else kind


static func look_of(kind: String) -> Array:
	var base: Array = KINDS[kind].look
	return [base[0],Color(base[1]),base[2],Color(base[3]),base[4]]


static func fresh(kind: String, at: Vector3, yaw := 0.0, size := Vector3.ZERO, look := []) -> Dictionary:
	return {"k":kind,"at":at,"yaw":yaw,"size":size if size!=Vector3.ZERO else KINDS[kind].size,"look":look if not look.is_empty() else look_of(kind)}


static func price(part: Dictionary) -> int:
	var row: Dictionary = KINDS[part.k]
	var size: Vector3 = part.size
	var total: float = row.price
	match row.unit:
		"front": total *= size.x*size.y
		"top": total *= size.x*size.z
		"tall": total *= size.y
		"long": total *= size.x
		"bulk": total *= maxf(0.25,size.x*size.y*size.z)
	for hole: Array in part.get("holes",[]):
		total += OPENINGS[hole[0]].price
	return maxi(5,roundi(total/5.0)*5)


## Nur gültige Teile (kommt übers Netz und aus Spielständen). {} heißt: weg damit.
static func clean(raw: Variant, half: float) -> Dictionary:
	if not raw is Dictionary or not KINDS.has(raw.get("k")) or not raw.get("at") is Vector3 or not raw.get("size") is Vector3 or not (raw.at as Vector3).is_finite() or not (raw.size as Vector3).is_finite():
		return {}
	var row: Dictionary = KINDS[raw.k]
	var yaw: Variant = raw.get("yaw",0.0)
	if not (yaw is float or yaw is int) or not is_finite(yaw):
		return {}
	var part := {"k":str(raw.k),"at":raw.at,"yaw":wrapf(float(yaw),-PI,PI),"size":(raw.size as Vector3).clamp(row.low,row.high),"look":_clean_look(raw.get("look"),look_of(raw.k))}
	if not fits(part,half):
		return {}
	var sides: Variant = raw.get("looks")
	if sides is Dictionary and not sides.is_empty():
		var kept := {}
		for side: Variant in sides:
			if side is int and side>=0 and side<6:
				kept[side] = _clean_look(sides[side],part.look)
		part.looks = kept
	var holes: Variant = raw.get("holes")
	if holes is Array and part.k in ["wall","halfwall","glasswall"]:
		var kept := []
		for hole: Variant in holes:
			if hole is Array and hole.size()>=5 and OPENINGS.has(hole[0]) and kept.size()<40:
				var good := true
				for i in range(1,5):
					good = good and (hole[i] is float or hole[i] is int) and is_finite(hole[i])
				if good and hole[3]>0.1 and hole[4]>0.1 and absf(hole[1])+hole[3]*0.5<=part.size.x*0.5+0.01 and hole[2]>=-0.01 and hole[2]+hole[4]<=part.size.y+0.01:
					kept.append([str(hole[0]),float(hole[1]),maxf(0.0,hole[2]),float(hole[3]),float(hole[4]),bool(hole[5]) if hole.size()>5 else false])
		if not kept.is_empty():
			part.holes = kept
	var prints: Variant = raw.get("stick")
	if prints is Array:
		var kept := []
		for print: Variant in prints:
			if print is Array and print.size()==6 and print[0] is int and print[0]>=0 and print[0]<24 and print[1] is int and print[1]>=0 and print[1]<6 and kept.size()<12 \
				and [2,3,4,5].all(func(i): return (print[i] is float or print[i] is int) and is_finite(print[i])):
				kept.append([print[0],print[1],float(print[2]),float(print[3]),clampf(print[4],0.05,12.0),float(print[5])])
		if not kept.is_empty():
			part.stick = kept
	if raw.get("text") is String:
		part.text = (raw.text as String).replace("\n"," ").left(40)
	if raw.get("open") is int:
		part.open = int(raw.open)&63
	return part


static func _clean_look(raw: Variant, fallback: Array) -> Array:
	if not raw is Array or raw.size()!=5 or not raw[0] is int or not raw[1] is Color or not raw[2] is int or not raw[3] is Color or not (raw[4] is float or raw[4] is int) or not is_finite(raw[4]):
		return fallback
	return [clampi(raw[0],0,MATERIALS.size()-1),(raw[1] as Color).clamp(),clampi(raw[2],0,15),(raw[3] as Color).clamp(),clampf(raw[4],0.05,20.0)]


## Liegt das Teil ganz auf dem Grundstück?
static func fits(part: Dictionary, half: float) -> bool:
	var size: Vector3 = part.size
	if part.at.y<-14.01 or part.at.y+size.y>200.0:
		return false
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var spot: Vector3 = part.at+Basis(Vector3.UP,part.yaw)*Vector3(corner.x*size.x*0.5,0,corner.y*size.z*0.5)
		if absf(spot.x)>half+0.06 or absf(spot.z)>half+0.06:
			return false
	return true


static func pose(part: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,part.yaw),part.at)


## Kasten um das Teil im Grundstück.
static func bounds(part: Dictionary) -> AABB:
	var size: Vector3 = part.size
	return pose(part)*AABB(Vector3(-size.x*0.5,0,-size.z*0.5),size)


## Lange Teile werden in Stücke zerlegt, damit jedes in seinen Block passt: [[Mitte x, Mitte z, breit, tief]].
static func tiles(part: Dictionary) -> Array:
	var size: Vector3 = part.size
	var along := maxi(1,ceili(size.x/TILE)) if KINDS[part.k].mode in ["line","area"] and not String(part.k).begins_with("roof") else 1
	var deep := maxi(1,ceili(size.z/TILE)) if part.k in ["slab","slab_glass","path"] else 1
	var list := []
	for i in along:
		for j in deep:
			list.append([(i+0.5)*size.x/along-size.x*0.5,(j+0.5)*size.z/deep-size.z*0.5,size.x/along,size.z/deep])
	return list


## Räume, die andere Teile freihalten: Aufzug, Schacht, Treppe und Rampe schneiden sich selbst durch Decken und Wände.
static func cutter(part: Dictionary) -> AABB:
	var size: Vector3 = part.size
	match part.k:
		"elevator":
			return AABB(Vector3(-size.x*0.5,0.01,-size.z*0.5),Vector3(size.x,size.y-0.02,size.z))
		"duct":
			return AABB(Vector3(-size.x*0.5,0.0,-size.z*0.5),size)
		"stairs","ramp":
			# Kopffreiheit: Nur der Teil, über dem man sich sonst den Kopf stößt.
			var free := clampf((size.y-2.9)/size.y,0.0,0.85)
			return AABB(Vector3(-size.x*0.5,size.y-0.6,-size.z*0.5),Vector3(size.x,0.62,size.z*(1.0-free)))
		"ladder":
			return AABB(Vector3(-0.45,1.2,-0.05),Vector3(0.9,size.y-1.15,1.0))
		"pool":
			return AABB(Vector3(-size.x*0.5,-0.2,-size.z*0.5),Vector3(size.x,size.y+0.25,size.z))
	return AABB()


# ---------------------------------------------------------------- Sammeln

class Batch:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var extra := PackedFloat32Array()
	var order := PackedInt32Array()
	var g_verts := PackedVector3Array()
	var g_normals := PackedVector3Array()
	var g_order := PackedInt32Array()
	var s_verts := PackedVector3Array()
	var s_normals := PackedVector3Array()
	var s_uv := PackedVector2Array()
	var s_order := PackedInt32Array()
	## [Lage, Größe, Nummer des Teils]
	var shapes := []

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, look: Array, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
		var n := verts.size()
		verts.append_array([a,b,c,d])
		normals.append_array([normal,normal,normal,normal])
		var tint: Color = look[1]
		colors.append_array([tint,tint,tint,tint])
		uv.append_array([ua,ub,uc,ud])
		var kind := Vector2(look[0],look[4])
		uv2.append_array([kind,kind,kind,kind])
		var ink: Color = look[3]
		for i in 4:
			extra.append_array([ink.r,ink.g,ink.b,float(look[2])])
		order.append_array([n,n+1,n+2,n,n+2,n+3])

	## Kasten: pose im Grundstück, at und size im Teil. looks: sechs Oberflächen oder null zum Weglassen.
	func box(pose: Transform3D, at: Vector3, size: Vector3, looks: Array) -> void:
		var h := size*0.5
		var l := at-h
		var u := at+h
		var bx := pose.basis.x
		var by := pose.basis.y
		var bz := pose.basis.z
		var p000 := pose*l
		var p100 := pose*Vector3(u.x,l.y,l.z)
		var p010 := pose*Vector3(l.x,u.y,l.z)
		var p110 := pose*Vector3(u.x,u.y,l.z)
		var p001 := pose*Vector3(l.x,l.y,u.z)
		var p101 := pose*Vector3(u.x,l.y,u.z)
		var p011 := pose*Vector3(l.x,u.y,u.z)
		var p111 := pose*u
		if looks[0]!=null:
			quad(p011,p111,p101,p001,bz,looks[0],Vector2(l.x,u.y),Vector2(u.x,u.y),Vector2(u.x,l.y),Vector2(l.x,l.y))
		if looks[1]!=null:
			quad(p110,p010,p000,p100,-bz,looks[1],Vector2(-u.x,u.y),Vector2(-l.x,u.y),Vector2(-l.x,l.y),Vector2(-u.x,l.y))
		if looks[2]!=null:
			quad(p010,p110,p111,p011,by,looks[2],Vector2(l.x,-l.z),Vector2(u.x,-l.z),Vector2(u.x,-u.z),Vector2(l.x,-u.z))
		if looks[3]!=null:
			quad(p001,p101,p100,p000,-by,looks[3],Vector2(l.x,u.z),Vector2(u.x,u.z),Vector2(u.x,l.z),Vector2(l.x,l.z))
		if looks[4]!=null:
			quad(p111,p110,p100,p101,bx,looks[4],Vector2(-u.z,u.y),Vector2(-l.z,u.y),Vector2(-l.z,l.y),Vector2(-u.z,l.y))
		if looks[5]!=null:
			quad(p010,p011,p001,p000,-bx,looks[5],Vector2(l.z,u.y),Vector2(u.z,u.y),Vector2(u.z,l.y),Vector2(l.z,l.y))

	func glass(pose: Transform3D, at: Vector3, size: Vector3) -> void:
		var h := size*0.5
		for way in ([1.0,-1.0] if size.z<size.y else []):
			_pane(pose,[at+Vector3(-h.x*way,h.y,h.z*way),at+Vector3(h.x*way,h.y,h.z*way),at+Vector3(h.x*way,-h.y,h.z*way),at+Vector3(-h.x*way,-h.y,h.z*way)],Vector3(0,0,way))
		if size.z>=size.y:
			_pane(pose,[at+Vector3(-h.x,h.y,-h.z),at+Vector3(h.x,h.y,-h.z),at+Vector3(h.x,h.y,h.z),at+Vector3(-h.x,h.y,h.z)],Vector3.UP)
			_pane(pose,[at+Vector3(-h.x,-h.y,h.z),at+Vector3(h.x,-h.y,h.z),at+Vector3(h.x,-h.y,-h.z),at+Vector3(-h.x,-h.y,-h.z)],Vector3.DOWN)

	func _pane(pose: Transform3D, points: Array, normal: Vector3) -> void:
		var n := g_verts.size()
		for point: Vector3 in points:
			g_verts.append(pose*point)
			g_normals.append(pose.basis*normal)
		g_order.append_array([n,n+1,n+2,n,n+2,n+3])

	func sticker(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, tile: int) -> void:
		var n := s_verts.size()
		s_verts.append_array([a,b,c,d])
		s_normals.append_array([normal,normal,normal,normal])
		var from := Vector2(tile%6,tile/6)*Vector2(1.0/6.0,0.25)
		var step := Vector2(1.0/6.0,0.25)
		s_uv.append_array([from,from+Vector2(step.x,0),from+step,from+Vector2(0,step.y)])
		s_order.append_array([n,n+1,n+2,n,n+2,n+3])

	## Senkrechtes Rohr oder Kegel, eben schattiert genügt nicht: Normalen laufen rund.
	func tube(pose: Transform3D, at: Vector3, bottom: Vector2, top: Vector2, high: float, count: int, look: Array, caps := true, cap_look := []) -> void:
		var tint := look
		var round_length := TAU*maxf(bottom.x,top.x)
		var slope := (bottom.x-top.x)/maxf(0.01,high)
		for i in count:
			var a := TAU*i/count
			var b := TAU*(i+1)/count
			var ca := Vector3(sin(a),0,cos(a))
			var cb := Vector3(sin(b),0,cos(b))
			var la := pose*(at+Vector3(ca.x*bottom.x,0,ca.z*bottom.y))
			var lb := pose*(at+Vector3(cb.x*bottom.x,0,cb.z*bottom.y))
			var ha := pose*(at+Vector3(ca.x*top.x,high,ca.z*top.y))
			var hb := pose*(at+Vector3(cb.x*top.x,high,cb.z*top.y))
			var n := verts.size()
			var ua := round_length*i/count
			var ub := round_length*(i+1)/count
			quad(ha,hb,lb,la,Vector3.UP,tint,Vector2(ua,high),Vector2(ub,high),Vector2(ub,0),Vector2(ua,0))
			var na := (pose.basis*(ca+Vector3.UP*slope)).normalized()
			var nb := (pose.basis*(cb+Vector3.UP*slope)).normalized()
			normals[n] = na
			normals[n+1] = nb
			normals[n+2] = nb
			normals[n+3] = na
			if caps:
				var over: Array = cap_look if not cap_look.is_empty() else tint
				if top.x>0.01:
					var middle := pose*(at+Vector3.UP*high)
					quad(middle,hb,ha,middle,pose.basis.y,over,Vector2.ZERO,Vector2(cb.x,cb.z)*top.x,Vector2(ca.x,ca.z)*top.x,Vector2.ZERO)
				if bottom.x>0.01:
					var middle := pose*at
					quad(middle,la,lb,middle,-pose.basis.y,over,Vector2.ZERO,Vector2(ca.x,ca.z)*bottom.x,Vector2(cb.x,cb.z)*bottom.x,Vector2.ZERO)

	func solid(pose: Transform3D, at: Vector3, size: Vector3, id: int) -> void:
		shapes.append([pose*Transform3D(Basis.IDENTITY,at),size,id])

	func mesh_arrays() -> Array:
		var result := []
		if not verts.is_empty():
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_TEX_UV] = uv
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
			arrays[Mesh.ARRAY_CUSTOM0] = extra
			arrays[Mesh.ARRAY_INDEX] = order
			result.append(["solid",arrays])
		if not g_verts.is_empty():
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = g_verts
			arrays[Mesh.ARRAY_NORMAL] = g_normals
			arrays[Mesh.ARRAY_INDEX] = g_order
			result.append(["glass",arrays])
		if not s_verts.is_empty():
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = s_verts
			arrays[Mesh.ARRAY_NORMAL] = s_normals
			arrays[Mesh.ARRAY_TEX_UV] = s_uv
			arrays[Mesh.ARRAY_INDEX] = s_order
			result.append(["sticker",arrays])
		return result


# ---------------------------------------------------------------- Bauen

## Oberflächen aller sechs Seiten.
static func faces(part: Dictionary) -> Array:
	var own: Dictionary = part.get("looks",{})
	var list := []
	for side in 6:
		list.append(own.get(side,part.look))
	return list


## Rechteck minus Löcher, ergibt Rechtecke.
static func carve(area: Rect2, holes: Array) -> Array[Rect2]:
	var pieces: Array[Rect2] = [area]
	for hole: Rect2 in holes:
		var next: Array[Rect2] = []
		for piece in pieces:
			var cut := piece.intersection(hole)
			if cut.size.x<0.005 or cut.size.y<0.005:
				next.append(piece)
				continue
			if cut.position.x-piece.position.x>0.004:
				next.append(Rect2(piece.position,Vector2(cut.position.x-piece.position.x,piece.size.y)))
			if piece.end.x-cut.end.x>0.004:
				next.append(Rect2(Vector2(cut.end.x,piece.position.y),Vector2(piece.end.x-cut.end.x,piece.size.y)))
			if cut.position.y-piece.position.y>0.004:
				next.append(Rect2(Vector2(cut.position.x,piece.position.y),Vector2(cut.size.x,cut.position.y-piece.position.y)))
			if piece.end.y-cut.end.y>0.004:
				next.append(Rect2(Vector2(cut.position.x,cut.end.y),Vector2(cut.size.x,piece.end.y-cut.end.y)))
		pieces = next
	return pieces


## Wo andere Teile durch diese Wand oder Decke gehen: Rechtecke in der Fläche des Teils (Wand x/y, Decke x/z).
static func cuts(part: Dictionary, cutters: Array) -> Array[Rect2]:
	var found: Array[Rect2] = []
	if cutters.is_empty():
		return found
	var back := pose(part).affine_inverse()
	var size: Vector3 = part.size
	var flat: bool = part.k in ["slab","slab_glass","path"]
	var own := AABB(Vector3(-size.x*0.5,0,-size.z*0.5),size)
	for other: Dictionary in cutters:
		if other.k=="pool" and not flat or other.k in ["stairs","ramp","ladder"] and not flat:
			continue
		var box: AABB = (back*pose(other))*cutter(other)
		var over := own.intersection(box)
		if over.size.x<0.02 or over.size.y<0.005 or over.size.z<0.005:
			continue
		# Eine Wand direkt am Schacht entlang bleibt ganz: Nur wer hindurchgeht, schneidet.
		if not flat and box.position.z>-size.z*0.5-0.02 and other.k=="elevator":
			continue
		found.append(Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z)) if flat else Rect2(Vector2(box.position.x,box.position.y),Vector2(box.size.x,box.size.y)))
	return found


## Teil in den Sammler schreiben. wanted: nur diese Stücke (Nummern aus tiles), leer = alle. near: Teile, die durch andere
## hindurchgehen; ducts: belegte Schachtplätze für offene Übergänge.
static func build(batch: Batch, part: Dictionary, id: int, wanted: Array, near: Array, ducts: Dictionary) -> void:
	var size: Vector3 = part.size
	var where := pose(part)
	var looks := faces(part)
	var pieces := tiles(part)
	var all := wanted.is_empty()
	match part.k:
		"wall","halfwall","glasswall":
			var gaps := cuts(part,near)
			for hole: Array in part.get("holes",[]):
				gaps.append(Rect2(hole[1]-hole[3]*0.5,hole[2],hole[3],hole[4]))
			for n in pieces.size():
				if not all and n not in wanted:
					continue
				var tile: Array = pieces[n]
				for piece in carve(Rect2(tile[0]-tile[2]*0.5,0,tile[2],size.y),gaps):
					var middle := piece.get_center()
					if part.k=="glasswall":
						_pane_wall(batch,where,piece,size.z,looks)
					else:
						batch.box(where,Vector3(middle.x,middle.y,0),Vector3(piece.size.x,piece.size.y,size.z),looks)
					batch.solid(where,Vector3(middle.x,middle.y,0),Vector3(piece.size.x,piece.size.y,size.z),id)
			if all or 0 in wanted:
				for hole: Array in part.get("holes",[]):
					_opening(batch,where,hole,size.z,id)
		"slab","slab_glass","path":
			var gaps := cuts(part,near)
			for n in pieces.size():
				if not all and n not in wanted:
					continue
				var tile: Array = pieces[n]
				for piece in carve(Rect2(tile[0]-tile[2]*0.5,tile[1]-tile[3]*0.5,tile[2],tile[3]),gaps):
					var middle := piece.get_center()
					var at := Vector3(middle.x,size.y*0.5,middle.y)
					var box := Vector3(piece.size.x,size.y,piece.size.y)
					if part.k=="slab_glass":
						batch.glass(where,at,box)
						for side in [-1.0,1.0]:
							batch.box(where,at+Vector3(side*(box.x*0.5-0.03),0,0),Vector3(0.06,box.y+0.01,box.z),looks)
							batch.box(where,at+Vector3(0,0,side*(box.z*0.5-0.03)),Vector3(box.x,box.y+0.01,0.06),looks)
					else:
						batch.box(where,at,box,looks)
					batch.solid(where,at,box,id)
		"beam","box","post":
			for n in pieces.size():
				if all or n in wanted:
					var tile: Array = pieces[n]
					batch.box(where,Vector3(tile[0],size.y*0.5,0),Vector3(tile[2],size.y,size.z),looks)
					batch.solid(where,Vector3(tile[0],size.y*0.5,0),Vector3(tile[2],size.y,size.z),id)
		"hedge":
			for n in pieces.size():
				if all or n in wanted:
					var tile: Array = pieces[n]
					batch.box(where,Vector3(tile[0],size.y*0.5,0),Vector3(tile[2],size.y,size.z),looks)
					var steps := maxi(1,int(tile[2]/0.8))
					for i in steps:
						var bump := 0.10+0.10*absf(sin(i*2.7+tile[0]))
						batch.box(where,Vector3(tile[0]-tile[2]*0.5+(i+0.5)*tile[2]/steps,size.y,0.05*sin(i*4.1)),Vector3(tile[2]/steps*0.8,bump*2.0,size.z*0.8),looks)
					batch.solid(where,Vector3(tile[0],size.y*0.5,0),Vector3(tile[2],size.y,size.z),id)
		"pillar","drum":
			batch.tube(where,Vector3.ZERO,Vector2(size.x,size.z)*0.5,Vector2(size.x,size.z)*0.5,size.y,14 if size.x<1.2 else 28,part.look,true,looks[2])
			if part.k=="pillar" and size.y>1.5:
				for y in [0.0,size.y-0.14]:
					batch.box(where,Vector3(0,y+0.07,0),Vector3(size.x*1.35,0.14,size.z*1.35),looks)
			batch.solid(where,Vector3(0,size.y*0.5,0),Vector3(size.x*0.86,size.y,size.z*0.86),id)
			batch.solid(where*Transform3D(Basis(Vector3.UP,PI*0.25),Vector3.ZERO),Vector3(0,size.y*0.5,0),Vector3(minf(size.x,size.z)*0.86,size.y,minf(size.x,size.z)*0.86),id)
		"cone":
			batch.tube(where,Vector3.ZERO,Vector2(size.x,size.z)*0.5,Vector2.ZERO,size.y,20,part.look)
			for i in 3:
				var share := 1.0-(i+0.5)/3.0
				batch.solid(where,Vector3(0,size.y*(i+0.5)/3.0,0),Vector3(size.x*share*0.8,size.y/3.0,size.z*share*0.8),id)
		"wedge":
			_wedge(batch,where,size,looks,id)
		"stairs":
			_stairs(batch,where,size,looks,id)
		"ramp":
			_wedge(batch,where,size,looks,id,true)
		"ladder":
			for side in [-1.0,1.0]:
				batch.box(where,Vector3(side*size.x*0.5,size.y*0.5,0),Vector3(0.05,size.y,0.06),looks)
			for i in int(size.y/0.3):
				batch.box(where,Vector3(0,0.2+i*0.3,0),Vector3(size.x,0.035,0.035),looks)
		"elevator":
			_shaft(batch,where,size,looks,id)
		"roof_gable","roof_shed","roof_hip":
			_roof(batch,where,part.k,size,looks,id)
		"fence","railing":
			for n in pieces.size():
				if not all and n not in wanted:
					continue
				var tile: Array = pieces[n]
				var bars := maxi(2,roundi(tile[2]/(0.19 if part.k=="fence" else 0.16)))
				for y in ([0.15,size.y-0.12] if part.k=="fence" else [size.y-0.03,0.10]):
					batch.box(where,Vector3(tile[0],y,0),Vector3(tile[2],0.05,size.z),looks)
				var thin := [looks[0],looks[1],null,null,looks[4],looks[5]]
				for i in bars:
					var x: float = tile[0]-tile[2]*0.5+(i+0.5)*tile[2]/bars
					batch.box(where,Vector3(x,size.y*0.5,0),Vector3(0.024,size.y,0.024),thin)
				for end in [-1.0,1.0]:
					batch.box(where,Vector3(tile[0]+end*(tile[2]*0.5-0.04),size.y*0.5+0.04,0),Vector3(0.08,size.y+0.08,maxf(size.z,0.08)),looks)
				batch.solid(where,Vector3(tile[0],size.y*0.5,0),Vector3(tile[2],size.y,0.08),id)
		"planks":
			for n in pieces.size():
				if not all and n not in wanted:
					continue
				var tile: Array = pieces[n]
				var boards := maxi(1,roundi(tile[2]/0.16))
				for i in boards:
					var x: float = tile[0]-tile[2]*0.5+(i+0.5)*tile[2]/boards
					batch.box(where,Vector3(x,size.y*0.5+0.02*(i%2),0.0),Vector3(tile[2]/boards*0.9,size.y,0.03),looks)
				for y in [0.35,size.y-0.35]:
					batch.box(where,Vector3(tile[0],y,-0.035),Vector3(tile[2],0.09,0.04),looks)
				batch.solid(where,Vector3(tile[0],size.y*0.5,0),Vector3(tile[2],size.y,0.09),id)
		"gate":
			# Der Flügel bewegt sich (plot_site.gd), hier stehen Pfosten und Laufschiene.
			for side in [-1.0,1.0]:
				batch.box(where,Vector3(side*(size.x*0.5-0.1),size.y*0.5+0.1,0),Vector3(0.2,size.y+0.2,0.24),looks)
				batch.solid(where,Vector3(side*(size.x*0.5-0.1),size.y*0.5+0.1,0),Vector3(0.2,size.y+0.2,0.24),id)
			batch.box(where,Vector3(0,0.01,0),Vector3(size.x,0.02,0.07),looks)
		"rollup":
			for side in [-1.0,1.0]:
				batch.box(where,Vector3(side*(size.x*0.5-0.05),size.y*0.5,0),Vector3(0.1,size.y,size.z+0.1),looks)
				batch.solid(where,Vector3(side*(size.x*0.5-0.05),size.y*0.5,0),Vector3(0.1,size.y,size.z+0.1),id)
			batch.box(where,Vector3(0,size.y-0.16,0),Vector3(size.x,0.32,size.z+0.24),looks)
			batch.solid(where,Vector3(0,size.y-0.16,0),Vector3(size.x,0.32,size.z+0.24),id)
		"barrier":
			batch.box(where,Vector3(-size.x*0.5+0.15,0.5,0),Vector3(0.3,1.0,0.3),[look_plain("#3a4247")]+[look_plain("#3a4247")]+[look_plain("#3a4247")]+[null]+[look_plain("#3a4247")]+[look_plain("#3a4247")])
			batch.solid(where,Vector3(-size.x*0.5+0.15,0.5,0),Vector3(0.3,1.0,0.3),id)
		"slot":
			var top := [null,null,part.look,null,null,null]
			for side in [-1.0,1.0]:
				batch.box(where,Vector3(side*(size.x*0.5-0.05),0.006,0),Vector3(0.1,0.012,size.z),top)
			batch.box(where,Vector3(0,0.006,-size.z*0.5+0.05),Vector3(size.x,0.012,0.1),top)
		"duct":
			_duct(batch,where,part,looks,id,ducts)
		"lamp":
			batch.box(where,Vector3(0,size.y*0.5,0),size,looks)
			batch.box(where,Vector3(0,size.y+0.01,0),Vector3(size.x+0.05,0.02,size.z+0.05),[look_plain("#d8dadb"),look_plain("#d8dadb"),look_plain("#d8dadb"),null,look_plain("#d8dadb"),look_plain("#d8dadb")])
		"neon":
			for n in pieces.size():
				if all or n in wanted:
					var tile: Array = pieces[n]
					batch.box(where,Vector3(tile[0],size.y*0.5,0),Vector3(tile[2],size.y,size.z),looks)
		"lantern":
			batch.tube(where,Vector3.ZERO,Vector2.ONE*0.06,Vector2.ONE*0.04,size.y-0.4,8,part.look)
			batch.box(where,Vector3(0,size.y-0.22,0),Vector3(size.x*0.8,0.34,size.z*0.8),_same([14,Color("#ffe2a8"),0,Color.WHITE,1.0]))
			batch.box(where,Vector3(0,size.y-0.02,0),Vector3(size.x*1.1,0.05,size.z*1.1),looks)
			batch.solid(where,Vector3(0,size.y*0.5,0),Vector3(0.14,size.y,0.14),id)
		"pool":
			_pool(batch,where,size,looks,id)
		"tree":
			var bark := [4,Color("#5d4531"),0,Color.WHITE,1.0]
			batch.tube(where,Vector3.ZERO,Vector2.ONE*size.x*0.055,Vector2.ONE*size.x*0.035,size.y*0.5,8,bark,false)
			for i in 5:
				var share := i/4.0
				var spot := Vector3(sin(i*2.4)*size.x*0.13,size.y*(0.36+share*0.34),cos(i*2.4)*size.z*0.13)
				_ball(batch,where,spot,Vector3(size.x*0.34*(1.0-share*0.25),size.y*0.17,size.z*0.34*(1.0-share*0.25)),part.look)
			batch.solid(where,Vector3(0,size.y*0.25,0),Vector3(size.x*0.11,size.y*0.5,size.x*0.11),id)
		"palm":
			var bark := [4,Color("#86694a"),0,Color.WHITE,1.0]
			batch.tube(where,Vector3.ZERO,Vector2.ONE*0.20,Vector2.ONE*0.13,size.y-0.3,8,bark,false)
			for i in 9:
				var turn := Basis(Vector3.UP,TAU*i/9.0)
				var reach := size.x*0.5
				for step in 3:
					var tilt := 0.25-step*0.5
					var from := Vector3(0,size.y-0.3+[0.0,0.22,0.12][step]*size.x*0.25,reach*step/3.0)
					batch.box(where*Transform3D(turn,Vector3.ZERO)*Transform3D(Basis(Vector3.RIGHT,-tilt),from),Vector3(0,0,reach/6.0),Vector3(0.42-step*0.10,0.03,reach/2.8),_same(part.look))
			batch.solid(where,Vector3(0,size.y*0.5,0),Vector3(0.32,size.y,0.32),id)
		"bed":
			var earth := [11,Color("#5a4330"),0,Color.WHITE,1.0]
			batch.box(where,Vector3(0,size.y*0.5-0.02,0),Vector3(size.x-0.1,size.y,size.z-0.1),_same(earth))
			var stone := _same([2,Color("#9b968b"),0,Color.WHITE,1.0])
			for side in [-1.0,1.0]:
				batch.box(where,Vector3(0,size.y*0.5,side*(size.z*0.5-0.05)),Vector3(size.x,size.y+0.06,0.1),stone)
				batch.box(where,Vector3(side*(size.x*0.5-0.05),size.y*0.5,0),Vector3(0.1,size.y+0.06,size.z),stone)
			var across := mini(14,maxi(1,int(size.x/0.45)))
			var deep := mini(10,maxi(1,int(size.z/0.45)))
			for i in across:
				for j in deep:
					var spot := Vector3((i+0.5)/across-0.5,0,(j+0.5)/deep-0.5)*Vector3(size.x-0.3,0,size.z-0.3)+Vector3(sin(i*7.1+j*3.3)*0.08,size.y,cos(i*2.9+j*5.7)*0.08)
					var high := 0.22+0.14*absf(sin(i*3.7+j*1.9))
					batch.box(where,spot+Vector3.UP*high*0.5,Vector3(0.03,high,0.03),_same([0,Color("#477a37"),0,Color.WHITE,1.0]))
					batch.box(where,spot+Vector3.UP*high,Vector3(0.14,0.08,0.14),_same(part.look if (i+j)%3 else [0,Color("#f7dc8b"),0,Color.WHITE,1.0]))
			batch.solid(where,Vector3(0,size.y*0.5,0),size,id)
		"fountain":
			var stone: Array = part.look
			batch.tube(where,Vector3.ZERO,Vector2(size.x,size.z)*0.5,Vector2(size.x,size.z)*0.5,0.5,28,stone,true)
			batch.tube(where,Vector3.UP*0.5,Vector2(size.x,size.z)*0.45,Vector2(size.x,size.z)*0.45,0.02,28,[14,Color("#58a9c2"),0,Color.WHITE,1.0],true)
			batch.tube(where,Vector3.UP*0.5,Vector2.ONE*size.x*0.06,Vector2.ONE*size.x*0.05,size.y-0.9,12,stone,true)
			batch.tube(where,Vector3.UP*(size.y-0.42),Vector2.ONE*size.x*0.07,Vector2.ONE*size.x*0.22,0.22,18,stone,true)
			batch.tube(where,Vector3.UP*(size.y-0.2),Vector2.ONE*0.05,Vector2.ONE*0.015,0.5,8,[14,Color("#bfe9f5"),0,Color.WHITE,1.0],true)
			batch.solid(where,Vector3(0,0.26,0),Vector3(size.x*0.72,0.52,size.z*0.72),id)
			batch.solid(where,Vector3(0,size.y*0.5,0),Vector3(size.x*0.14,size.y,size.x*0.14),id)
		"helipad":
			batch.box(where,Vector3(0,size.y*0.5,0),size,looks)
			var ink := [null,null,[0,part.look[3],0,Color.WHITE,1.0],null,null,null]
			var y := size.y+0.006
			var u := size.x*0.1
			for side in [-1.0,1.0]:
				batch.box(where,Vector3(side*u*1.4,y,0),Vector3(u*0.6,0.012,u*4.4),ink)
			batch.box(where,Vector3(0,y,0),Vector3(u*2.4,0.012,u*0.6),ink)
			for i in 24:
				batch.box(where*Transform3D(Basis(Vector3.UP,TAU*i/24.0),Vector3.ZERO),Vector3(0,y,size.x*0.44),Vector3(size.x*0.10,0.012,u*0.35),ink)
			batch.solid(where,Vector3(0,size.y*0.5,0),size,id)
		"sign":
			batch.box(where,Vector3(0,size.y*0.5,0),size,looks)
			batch.solid(where,Vector3(0,size.y*0.5,0),size,id)
	if all or 0 in wanted:
		_stickers(batch,where,part)


static func look_plain(tint: String) -> Array:
	return [0,Color(tint),0,Color.WHITE,1.0]


static func _same(look: Array) -> Array:
	return [look,look,look,look,look,look]


static func _pane_wall(batch: Batch, where: Transform3D, piece: Rect2, thick: float, looks: Array) -> void:
	var middle := piece.get_center()
	batch.glass(where,Vector3(middle.x,middle.y,0),Vector3(piece.size.x,piece.size.y,0.03))
	for side in [-1.0,1.0]:
		batch.box(where,Vector3(middle.x,middle.y+side*(piece.size.y*0.5-0.04),0),Vector3(piece.size.x,0.08,thick),looks)
	var posts := maxi(1,roundi(piece.size.x/2.0))
	for i in posts+1:
		batch.box(where,Vector3(clampf(piece.position.x+piece.size.x*i/posts,piece.position.x+0.04,piece.end.x-0.04),middle.y,0),Vector3(0.08,piece.size.y,thick),looks)


static func _opening(batch: Batch, where: Transform3D, hole: Array, thick: float, id: int) -> void:
	var row: Dictionary = OPENINGS[hole[0]]
	var wide: float = hole[3]
	var high: float = hole[4]
	var middle := Vector3(hole[1],hole[2]+high*0.5,0)
	var frame := _same(look_plain("#f0ede4" if not row.has("leaf") else "#7a614c"))
	if hole[0] in ["arch","hole"]:
		return
	var rim := 0.06
	for side in [-1.0,1.0]:
		batch.box(where,middle+Vector3(side*(wide*0.5-rim*0.5),0,0),Vector3(rim,high,thick+0.05),frame)
	batch.box(where,middle+Vector3(0,high*0.5-rim*0.5,0),Vector3(wide,rim,thick+0.05),frame)
	if not row.get("glass",false):
		return
	batch.box(where,middle-Vector3(0,high*0.5-rim*0.5,0),Vector3(wide,rim,thick+0.10),frame)
	batch.glass(where,middle,Vector3(wide-rim*2.0,high-rim*2.0,0.02))
	batch.solid(where,middle,Vector3(wide,high,0.06),id)
	if row.get("cross",false) and wide<2.0:
		batch.box(where,middle,Vector3(0.04,high,0.05),frame)
		batch.box(where,middle+Vector3(0,high*0.14,0),Vector3(wide,0.04,0.05),frame)
	elif wide>2.4:
		var posts := roundi(wide/1.5)
		for i in range(1,posts):
			batch.box(where,middle+Vector3(wide*(float(i)/posts-0.5),0,0),Vector3(0.05,high,0.06),frame)
	if row.get("bars",false):
		var steel := _same([8,Color("#2a2f33"),0,Color.WHITE,1.0])
		for i in maxi(2,int(wide/0.16)):
			batch.box(where,middle+Vector3((i+0.5)/maxi(2,int(wide/0.16))*wide-wide*0.5,0,thick*0.5+0.04),Vector3(0.025,high,0.025),steel)


## Keil: steigt nach hinten (-z) an. ramp: nur eine dicke Platte statt voll.
static func _wedge(batch: Batch, where: Transform3D, size: Vector3, looks: Array, id: int, thin := false) -> void:
	var w := size.x*0.5
	var d := size.z*0.5
	var slope := atan2(size.y,size.z)
	var length := Vector2(size.y,size.z).length()
	var up := (where.basis*Vector3(0,cos(slope),sin(slope))).normalized()
	var a := Vector3(-w,size.y,-d)
	var b := Vector3(w,size.y,-d)
	var c := Vector3(w,0,d)
	var e := Vector3(-w,0,d)
	batch.quad(where*a,where*b,where*c,where*e,up,looks[2],Vector2(-w,length),Vector2(w,length),Vector2(w,0),Vector2(-w,0))
	var thick := 0.25 if thin else 0.0
	if thin:
		var drop := Vector3.DOWN*thick
		batch.quad(where*(e+drop),where*(c+drop),where*(b+drop),where*(a+drop),-up,looks[3],Vector2(-w,0),Vector2(w,0),Vector2(w,length),Vector2(-w,length))
		for side in [-1.0,1.0]:
			var low := Vector3(side*w,0,d)
			var top := Vector3(side*w,size.y,-d)
			var look: Array = looks[4] if side>0 else looks[5]
			if side>0:
				batch.quad(where*low,where*top,where*(top+drop),where*(low+drop),where.basis.x,look,Vector2(0,0),Vector2(length,0),Vector2(length,-thick),Vector2(0,-thick))
			else:
				batch.quad(where*top,where*low,where*(low+drop),where*(top+drop),-where.basis.x,look,Vector2(0,0),Vector2(length,0),Vector2(length,-thick),Vector2(0,-thick))
	else:
		batch.quad(where*b,where*a,where*Vector3(-w,0,-d),where*Vector3(w,0,-d),-where.basis.z,looks[1],Vector2(0,size.y),Vector2(size.x,size.y),Vector2(size.x,0),Vector2(0,0))
		batch.quad(where*b,where*Vector3(w,0,-d),where*c,where*c,where.basis.x,looks[4],Vector2(0,size.y),Vector2(0,0),Vector2(size.z,0),Vector2(size.z,0))
		batch.quad(where*a,where*e,where*e,where*Vector3(-w,0,-d),-where.basis.x,looks[5],Vector2(0,size.y),Vector2(size.z,0),Vector2(size.z,0),Vector2(0,0))
		batch.quad(where*e,where*c,where*Vector3(w,0,-d),where*Vector3(-w,0,-d),-where.basis.y,looks[3],Vector2(0,0),Vector2(size.x,0),Vector2(size.x,size.z),Vector2(0,size.z))
	var plate := 0.25
	var lie := Transform3D(Basis(Vector3.RIGHT,slope),Vector3(0,size.y*0.5,0))
	batch.shapes.append([where*lie*Transform3D(Basis.IDENTITY,Vector3(0,-plate*0.5,0)),Vector3(size.x,plate,length),id])
	if not thin:
		# Darunter ist er voll: Stufen aus Kästen bis knapp unter die Schräge.
		for i in 4:
			var share := (i+0.5)/4.0
			var high := size.y*(1.0-(i+1.0)/4.0)
			if high>0.1:
				batch.solid(where,Vector3(0,high*0.5,-d+size.z*share),Vector3(size.x,high,size.z*0.25),id)


static func _stairs(batch: Batch, where: Transform3D, size: Vector3, looks: Array, id: int) -> void:
	var count := maxi(2,roundi(size.y/TREADS))
	var rise := size.y/count
	var run := size.z/count
	for i in count:
		var z := size.z*0.5-(i+0.5)*run
		var top := (i+1)*rise
		var body := minf(top,rise+0.16)
		batch.box(where,Vector3(0,top-body*0.5,z),Vector3(size.x,body,run+0.01),looks)
	var slope := atan2(size.y,size.z)
	var length := Vector2(size.y,size.z).length()
	batch.shapes.append([where*Transform3D(Basis(Vector3.RIGHT,slope),Vector3(0,size.y*0.5,0))*Transform3D(Basis.IDENTITY,Vector3(0,-0.05,0)),Vector3(size.x,0.2,length),id])


## Aufzugschacht: vorn (+z) in jeder Etage eine Öffnung. Kabine und Türen bewegen sich in plot_site.gd.
static func _shaft(batch: Batch, where: Transform3D, size: Vector3, looks: Array, id: int) -> void:
	var t := 0.12
	var stops := lift_stops(size.y)
	for piece in [[Vector3(-size.x*0.5+t*0.5,size.y*0.5,0),Vector3(t,size.y,size.z)],[Vector3(size.x*0.5-t*0.5,size.y*0.5,0),Vector3(t,size.y,size.z)],[Vector3(0,size.y*0.5,-size.z*0.5+t*0.5),Vector3(size.x-t*2.0,size.y,t)]]:
		batch.box(where,piece[0],piece[1],looks)
		batch.solid(where,piece[0],piece[1],id)
	var gaps := []
	for i in stops:
		gaps.append(Rect2(-0.6,i*LEVEL,1.2,2.2))
	for piece in carve(Rect2(-size.x*0.5+t,0,size.x-t*2.0,size.y),gaps):
		var middle := piece.get_center()
		batch.box(where,Vector3(middle.x,middle.y,size.z*0.5-t*0.5),Vector3(piece.size.x,piece.size.y,t),looks)
		batch.solid(where,Vector3(middle.x,middle.y,size.z*0.5-t*0.5),Vector3(piece.size.x,piece.size.y,t),id)
	batch.box(where,Vector3(0,size.y-0.06,0),Vector3(size.x,0.12,size.z),looks)
	batch.solid(where,Vector3(0,size.y-0.06,0),Vector3(size.x,0.12,size.z),id)
	var frame := _same(look_plain("#8f989d"))
	for i in stops:
		for side in [-1.0,1.0]:
			batch.box(where,Vector3(side*0.64,i*LEVEL+1.1,size.z*0.5+0.01),Vector3(0.08,2.2,0.06),frame)
		batch.box(where,Vector3(0,i*LEVEL+2.24,size.z*0.5+0.01),Vector3(1.36,0.08,0.06),frame)


static func lift_stops(high: float) -> int:
	return maxi(2,floori(high/LEVEL+0.01))


static func _roof(batch: Batch, where: Transform3D, kind: String, size: Vector3, looks: Array, id: int) -> void:
	var w := size.x*0.5
	var d := size.z*0.5
	var t := 0.18
	if kind=="roof_shed":
		_wedge(batch,where,size,looks,id)
		return
	if kind=="roof_gable":
		# First läuft entlang x, die Giebel liegen links und rechts.
		var slope := atan2(size.y,d)
		var length := Vector2(size.y,d).length()
		for side in [-1.0,1.0]:
			var lie := Transform3D(Basis(Vector3.UP,0.0 if side>0 else PI)*Basis(Vector3.RIGHT,slope),Vector3(0,size.y*0.5,side*d*0.5))
			var plate := where*lie
			batch.box(plate,Vector3(0,t*0.5,0.0),Vector3(size.x+0.5,t,length+0.35),looks)
			batch.shapes.append([plate*Transform3D(Basis.IDENTITY,Vector3(0,t*0.5,0)),Vector3(size.x+0.5,t,length+0.35),id])
			var tip := Vector3(side*w,size.y,0)
			var front := Vector3(side*w,0,d)
			var back := Vector3(side*w,0,-d)
			var wall: Array = looks[4] if side>0 else looks[5]
			if side>0:
				batch.quad(where*tip,where*back,where*front,where*front,where.basis.x,wall,Vector2(0,size.y),Vector2(d,0),Vector2(-d,0),Vector2(-d,0))
				batch.quad(where*tip,where*front,where*back,where*back,-where.basis.x,wall,Vector2(0,size.y),Vector2(-d,0),Vector2(d,0),Vector2(d,0))
			else:
				batch.quad(where*tip,where*front,where*back,where*back,-where.basis.x,wall,Vector2(0,size.y),Vector2(d,0),Vector2(-d,0),Vector2(-d,0))
				batch.quad(where*tip,where*back,where*front,where*front,where.basis.x,wall,Vector2(0,size.y),Vector2(-d,0),Vector2(d,0),Vector2(d,0))
			for i in 3:
				var share := 1.0-(i+0.5)/3.0
				batch.solid(where,Vector3(side*(w-0.06),size.y*(i+0.5)/3.0,0),Vector3(0.12,size.y/3.0,size.z*share),id)
		return
	# Zeltdach: vier Dreiecke auf eine Spitze.
	var tip := Vector3(0,size.y,0)
	var corners := [Vector3(-w,0,d),Vector3(w,0,d),Vector3(w,0,-d),Vector3(-w,0,-d)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i+1)%4]
		var normal := (b-a).cross(tip-a).normalized()
		var wide := a.distance_to(b)
		var high := ((a+b)*0.5).distance_to(tip)
		batch.quad(where*tip,where*b,where*a,where*a,where.basis*normal,looks[2],Vector2(0,high),Vector2(wide*0.5,0),Vector2(-wide*0.5,0),Vector2(-wide*0.5,0))
		batch.quad(where*tip,where*a,where*b,where*b,where.basis*-normal,looks[3],Vector2(0,high),Vector2(-wide*0.5,0),Vector2(wide*0.5,0),Vector2(wide*0.5,0))
	for i in 5:
		var share := 1.0-(i+0.4)/5.0
		batch.solid(where,Vector3(0,size.y*(i+0.5)/5.0,0),Vector3(size.x*share,size.y/5.0,size.z*share),id)


## Seitenbits wie SIDES. Übergänge zu Nachbarschächten sind offen, einzelne Seiten kann man selbst öffnen (Gitter).
const DUCT_WAYS := [Vector3i(0,0,1),Vector3i(0,0,-1),Vector3i(0,1,0),Vector3i(0,-1,0),Vector3i(1,0,0),Vector3i(-1,0,0)]


static func duct_cell(at: Vector3) -> Vector3i:
	return Vector3i((Vector3(at.x,at.y,at.z)/DUCT).round())


static func _duct(batch: Batch, where: Transform3D, part: Dictionary, looks: Array, id: int, ducts: Dictionary) -> void:
	var cell := duct_cell(part.at)
	var h := DUCT*0.5
	var t := 0.04
	var opened := int(part.get("open",0))
	for side in 6:
		var way: Vector3i = DUCT_WAYS[side]
		if ducts.has(cell+way):
			continue
		var out := Vector3(way)
		var at := Vector3(0,h,0)+out*(h-t*0.5)
		var plate := Vector3.ONE*DUCT-out.abs()*(DUCT-t)
		if opened&(1<<side):
			# Rahmen, damit man die Öffnung sieht.
			var u := Vector3(0,1,0) if side not in [2,3] else Vector3(0,0,1)
			var v := out.cross(u).abs()
			for s in [-1.0,1.0]:
				batch.box(where,at+u*s*(h-0.04),out.abs()*0.07+v*DUCT+u*0.08,looks)
				batch.box(where,at+v*s*(h-0.04),out.abs()*0.07+u*DUCT+v*0.08,looks)
			continue
		batch.box(where,at,plate,looks)
		batch.solid(where,at,plate,id)
	if ducts.has(cell+Vector3i(0,1,0)) or ducts.has(cell+Vector3i(0,-1,0)):
		# Sprossen an der Rückwand senkrechter Stücke.
		for i in 3:
			batch.box(where,Vector3(0,0.2+i*0.36,-h+0.10),Vector3(0.5,0.035,0.035),_same([8,Color("#5b6469"),0,Color.WHITE,1.0]))


static func _pool(batch: Batch, where: Transform3D, size: Vector3, looks: Array, id: int) -> void:
	# Oberkante auf Geländehöhe: at liegt auf dem Beckengrund.
	var t := 0.16
	batch.box(where,Vector3(0,t*0.5,0),Vector3(size.x,t,size.z),looks)
	batch.solid(where,Vector3(0,t*0.5,0),Vector3(size.x,t,size.z),id)
	for side in [-1.0,1.0]:
		for wall in [[Vector3(side*(size.x*0.5-t*0.5),size.y*0.5+0.02,0),Vector3(t,size.y+0.04,size.z)],[Vector3(0,size.y*0.5+0.02,side*(size.z*0.5-t*0.5)),Vector3(size.x,size.y+0.04,t)]]:
			batch.box(where,wall[0],wall[1],looks)
			batch.solid(where,wall[0],wall[1],id)
	# Flache Stufen zum Herauskommen.
	for i in 4:
		var high := size.y*(4-i)/5.0
		batch.box(where,Vector3(-size.x*0.5+t+0.2+i*0.35,high*0.5,-size.z*0.5+t+0.6),Vector3(0.36,high,1.2),looks)
		batch.solid(where,Vector3(-size.x*0.5+t+0.2+i*0.35,high*0.5,-size.z*0.5+t+0.6),Vector3(0.36,high,1.2),id)


static func _ball(batch: Batch, where: Transform3D, at: Vector3, radii: Vector3, look: Array) -> void:
	var rings := 4
	for i in rings:
		var a := PI*i/rings-PI*0.5
		var b := PI*(i+1)/rings-PI*0.5
		batch.tube(where,at+Vector3.UP*sin(a)*radii.y,Vector2(radii.x,radii.z)*cos(a),Vector2(radii.x,radii.z)*cos(b),(sin(b)-sin(a))*radii.y,9,look,false)


static func _stickers(batch: Batch, where: Transform3D, part: Dictionary) -> void:
	var size: Vector3 = part.size
	for print: Array in part.get("stick",[]):
		var pose := side_pose(size,int(print[1]))
		var middle := pose*Vector3(print[2],print[3],0.008)
		var turn := Basis(Vector3.BACK,-float(print[5]))
		var right := pose.basis*(turn*Vector3.RIGHT)*float(print[4])*0.5
		var up := pose.basis*(turn*Vector3.UP)*float(print[4])*0.5
		batch.sticker(where*(middle-right+up),where*(middle+right+up),where*(middle+right-up),where*(middle-right-up),where.basis*pose.basis.z,int(print[0]))


## Fläche einer Seite im Teil: x nach rechts, y nach oben, z heraus; Ursprung in der Mitte der Seite.
static func side_pose(size: Vector3, side: int) -> Transform3D:
	var c := Vector3(0,size.y*0.5,0)
	match side:
		0: return Transform3D(Basis.IDENTITY,c+Vector3(0,0,size.z*0.5))
		1: return Transform3D(Basis(Vector3.UP,PI),c-Vector3(0,0,size.z*0.5))
		2: return Transform3D(Basis(Vector3.RIGHT,-PI*0.5),c+Vector3(0,size.y*0.5,0))
		3: return Transform3D(Basis(Vector3.RIGHT,PI*0.5),c-Vector3(0,size.y*0.5,0))
		4: return Transform3D(Basis(Vector3.UP,PI*0.5),c+Vector3(size.x*0.5,0,0))
	return Transform3D(Basis(Vector3.UP,-PI*0.5),c-Vector3(size.x*0.5,0,0))
