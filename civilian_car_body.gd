extends RefCounted

const TRIM := Color("#222a2e")
const GLASS := Color("#486573")
const STEEL := Color("#8e999c")
static var meshes := {}
static var _finish: StandardMaterial3D
static var _glass: StandardMaterial3D
static var _glass_meshes := {}
static var _hood_meshes := {}
static var _lamp_meshes := {}
const SPORT_NOSE := [Vector3(0.65,0.57,-1.99),Vector3(0.86,0.67,-1.80),
	Vector3(0.94,0.82,-1.37),Vector3(0.92,0.86,-0.63)]
const SUPERCAR_NOSE := [Vector3(0.82,0.53,-2.05),Vector3(0.99,0.58,-1.88),
	Vector3(1.00,0.75,-1.31),Vector3(0.98,0.84,-0.80)]
const BIG_VAN_NOSE := [Vector3(0.98,0.89,-2.27),Vector3(1.08,0.96,-2.12),
	Vector3(1.11,1.03,-1.47),Vector3(1.11,1.08,-0.69)]
const HATCH_NOSE := [Vector3(0.69,0.67,-1.82),Vector3(0.81,0.74,-1.54),Vector3(0.84,0.81,-1.12),Vector3(0.85,0.88,-0.65)]
const WAGON_NOSE := [Vector3(0.77,0.74,-2.02),Vector3(0.87,0.79,-1.79),Vector3(0.92,0.87,-1.22),Vector3(0.92,0.94,-0.68)]
const MUSCLE_NOSE := [Vector3(0.93,0.76,-2.12),Vector3(0.98,0.78,-1.91),Vector3(0.98,0.86,-1.18),Vector3(0.97,0.88,-0.70)]
const NOSES := {"sport":SPORT_NOSE,"supercar":SUPERCAR_NOSE,"bigvan":BIG_VAN_NOSE,
	"hatchback":HATCH_NOSE,"wagon":WAGON_NOSE,"muscle":MUSCLE_NOSE}
const CABINS := {
	"bigvan": [1.035,0.96,1.08,2.13,-1.45,-1.01,0.43,0.51],
	"supercar": [0.83,0.62,0.84,1.30,-0.88,-0.30,0.49,1.05],
	"offroad": [0.83,0.79,1.00,1.92,-0.67,-0.46,1.66,1.78],
	"van": [0.87,0.84,1.02,2.22,-0.91,-0.44,1.88,2.0],
	"pickup": [0.81,0.73,1.0,1.78,-0.68,-0.41,0.50,0.61],
	"hatchback": [0.82,0.68,0.89,1.69,-0.67,-0.26,1.00,1.58],
	"wagon": [0.88,0.75,0.94,1.76,-0.68,-0.28,1.75,1.98],
	"muscle": [0.88,0.68,0.89,1.49,-0.70,-0.23,0.65,1.35]
}


const Kit := preload("res://paint_kit.gd")
## Markierfarbe: Damit wird jede Form einmal gebaut, um Lack von Anbauteilen zu unterscheiden.
const MARK := Color(1,0,1)
static var _shapes := {}


## Karosserie in Farbe. job färbt einzelne Bereiche (paint_kit.gd) um.
static func mesh_for(style: String, paint: Color, distant := false, job := {}) -> ArrayMesh:
	job = Kit.plain(job)
	var key := "%s/%s/%s/%s" % [style,paint.to_html(),distant,job]
	if meshes.has(key):
		return meshes[key]
	# Beim Mischen am Regler entstehen viele Farben, die niemand mehr braucht.
	if meshes.size()>220:
		meshes.clear()
	var form: Dictionary = shape(style,distant)
	var arrays: Array = form.arrays.duplicate()
	var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR].duplicate()
	var zones: PackedInt32Array = form.zones
	var lift: PackedFloat32Array = form.lift
	for face in zones.size():
		var zone := zones[face]
		var shade: Color
		if lift[face]>=0.0:
			# Genau die gewählte Farbe, sonst passt der Hexcode nicht zu Türen und Haube.
			var chosen: Color = job.get(zone,paint)
			shade = chosen.lightened(lift[face]*0.5)
		elif zone>=0 and job.has(zone):
			shade = job[zone]
		else:
			continue
		for corner in 3:
			tints[face*3+corner] = shade
	arrays[Mesh.ARRAY_COLOR] = tints
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	meshes[key] = mesh
	return mesh


## Form ohne Farbe: Ecken, je Dreieck der Bereich und wie stark der Lack dort aufgehellt ist (-1 = kein Lack).
static func shape(style: String, distant := false) -> Dictionary:
	var key := "%s/%s" % [style,distant]
	if _shapes.has(key):
		return _shapes[key]
	var arrays := _plain(style,MARK,distant).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var zones := PackedInt32Array()
	var lift := PackedFloat32Array()
	for face in points.size()/3:
		var a := points[face*3]
		var b := points[face*3+1]
		var c := points[face*3+2]
		var tint := tints[face*3]
		var painted := tint.r>0.98 and tint.b>0.98 and tint.g<0.2
		var zone := -1
		if painted:
			zone = _zone((a+b+c)/3.0,(b-a).cross(c-a).normalized().abs(),style)
		elif tint.is_equal_approx(TRIM) or tint.is_equal_approx(STEEL) or absf(tint.r-TRIM.r)<0.01 and absf(tint.g-TRIM.g)<0.01 or absf(tint.r-STEEL.r)<0.01 and absf(tint.g-STEEL.g)<0.01:
			zone = Kit.Zone.TRIM
		zones.append(zone)
		lift.append(tint.g if painted else -1.0)
		for corner in 3:
			tints[face*3+corner] = tint.linear_to_srgb()
	arrays[Mesh.ARRAY_COLOR] = tints
	if not distant:
		# Bereich je Fläche für Muster (coat.gdshader), 17 = unlackiert.
		var marks := PackedVector2Array()
		for zone in zones:
			for corner in 3:
				marks.append(Vector2(zone if zone>=0 else 17,0))
		arrays[Mesh.ARRAY_TEX_UV2] = marks
	_shapes[key] = {"arrays":arrays,"zones":zones,"lift":lift}
	return _shapes[key]


## Zu welchem Bereich gehört eine lackierte Fläche? at: Mitte, facing: Betrag der Normalen.
static func _zone(at: Vector3, facing: Vector3, style: String) -> int:
	var left := at.x<0.0
	var tall := style in ["van","bigvan"]
	if facing.z>0.7 and at.z<-1.3 and at.y<1.1:
		return Kit.Zone.FRONT
	if facing.z>0.7 and at.z>1.55:
		return Kit.Zone.TRUNK if at.y>1.0 else Kit.Zone.REAR
	if at.y>1.12:
		if tall and facing.x>0.7 and at.y<2.36:
			return Kit.Zone.SIDE_LEFT if left else Kit.Zone.SIDE_RIGHT
		if style=="pickup" and at.z>0.6:
			return Kit.Zone.SIDE_LEFT if left else Kit.Zone.SIDE_RIGHT
		return Kit.Zone.ROOF
	if facing.y>0.7 and absf(at.x)<0.72:
		return Kit.Zone.HOOD if at.z<-0.5 else Kit.Zone.TRUNK
	if at.z<-0.60:
		return Kit.Zone.FRONT_LEFT if left else Kit.Zone.FRONT_RIGHT
	return Kit.Zone.SIDE_LEFT if left else Kit.Zone.SIDE_RIGHT


## Limousine: glatte Kästen, vorn, Mitte und hinten getrennt, damit jeder Bereich seine Farbe haben kann.
static func _sedan(s: SurfaceTool, paint: Color) -> void:
	for span in [Vector2(-1.975,-0.62),Vector2(-0.62,0.62),Vector2(0.62,1.975)]:
		for side in [-1,1]:
			_box(s,Vector3(0.895,0.37,span.y-span.x),Vector3(side*0.4475,0.47,(span.x+span.y)*0.5),paint)
	_box(s,Vector3(1.72,0.29,0.76),Vector3(0,0.75,1.61),paint)
	_box(s,Vector3(1.59,0.095,1.89),Vector3(0,1.61,0.292),paint.lightened(0.05))
	for side in [-1,1]:
		_box(s,Vector3(0.071,0.55,0.075),Vector3(side*0.758,1.37,1.21),paint)
		_box(s,Vector3(0.074,0.49,0.060),Vector3(side*0.758,1.37,0.50),paint)


static func _plain(style: String, paint: Color, distant: bool) -> ArrayMesh:
	var key := "plain/%s/%s/%s" % [style,paint.to_html(),distant]
	if not meshes.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		match style:
			"": _sedan(surface,paint)
			"sport": _sport(surface,paint,distant)
			"supercar": _supercar(surface,paint,distant)
			"offroad": _offroad(surface,paint,distant)
			"van": _van(surface,paint,distant)
			"bigvan": _big_van(surface,paint,distant)
			"pickup": _pickup(surface,paint,distant)
			"hatchback","wagon","muscle": _road_variant(surface,style,paint,distant)
		if distant:
			var large := style=="bigvan"
			for side in [-1,1]:
				for z in ([-1.43,1.95] if large else [-1.25,1.24]):
					_box(surface,Vector3(0.24,0.65,0.65),Vector3(side*(1.04 if large else 0.88),0.34,z),TRIM)
			for side in [-1,1]:
				if style=="sport":
					_box(surface,Vector3(0.22,0.08,0.24),Vector3(side*0.70,0.77,-1.59),Color("#eee5c6"))
					_box(surface,Vector3(0.28,0.06,0.05),Vector3(side*0.52,0.63,1.98),Color("#bd333d"))
				elif style=="supercar":
					_append_supercar_lamp(surface,side,true,Color("#eee5c6"))
					_append_supercar_lamp(surface,side,false,Color("#bd333d"))
				elif large:
					_box(surface,Vector3(0.38,0.18,0.05),Vector3(side*0.76,0.79,-2.27),Color("#eee5c6"))
					_box(surface,Vector3(0.19,0.34,0.05),Vector3(side*0.95,0.96,3.04),Color("#bd333d"))
				elif style in ["hatchback","wagon","muscle"]:
					_box(surface,Vector3(0.25,0.12,0.05),road_lamp_position(style,side,true),Color("#eee5c6"))
					_box(surface,Vector3(0.23,0.13,0.05),road_lamp_position(style,side,false),Color("#bd333d"))
				else:
					_box(surface,Vector3(0.31,0.10,0.04),Vector3(side*0.65,0.72,-1.98),Color("#eee5c6"))
					_box(surface,Vector3(0.29,0.12,0.04),Vector3(side*0.65,0.72,1.98),Color("#bd333d"))
		surface.generate_normals()
		meshes[key] = surface.commit()
	return meshes[key]


static func _road_variant(s: SurfaceTool, style: String, paint: Color, distant: bool) -> void:
	var sections: Array[Vector3] = []
	sections.assign(NOSES[style])
	match style:
		"hatchback":
			sections.append_array([Vector3(0.85,0.89,0.59),Vector3(0.86,0.90,1.20),Vector3(0.80,0.89,1.66),Vector3(0.75,0.82,1.80)])
			for side in [-1,1]:
				_box(s,Vector3(0.13,0.38,0.06),Vector3(side*0.72,1.11,1.69),Color("#ae343c"))
		"wagon":
			sections.append_array([Vector3(0.92,0.94,0.62),Vector3(0.93,0.94,1.28),Vector3(0.93,0.94,1.96),Vector3(0.85,0.86,2.08)])
			for side in [-1,1]:
				_box(s,Vector3(0.064,0.075,1.58),Vector3(side*0.53,1.80,0.74),TRIM)
		"muscle":
			sections.append_array([Vector3(0.96,0.89,0.62),Vector3(0.99,0.91,1.30),Vector3(0.96,0.93,1.83),Vector3(0.92,0.86,2.05)])
			_box(s,Vector3(1.59,0.23,0.055),Vector3(0,0.57,-2.13),TRIM)
			_box(s,Vector3(1.66,0.07,0.096),Vector3(0,0.46,-2.15),STEEL)
			_box(s,Vector3(1.67,0.07,0.12),Vector3(0,0.89,1.97),TRIM)
	_sculpted_body(s,sections,0.33,paint,distant)
	_cabin(s,style,paint,distant,false)


static func road_lamp_position(style: String, side: int, front: bool) -> Vector3:
	match style:
		"hatchback": return Vector3(side*0.52,0.62,-1.836 if front else 1.813)
		"wagon": return Vector3(side*0.64,0.68,-2.035 if front else 2.094)
		"muscle": return Vector3(side*0.72,0.65,-2.154 if front else 2.071)
	return Vector3.ZERO


static func _sport(s: SurfaceTool, paint: Color, distant: bool) -> void:
	# Round nose, pinched doors and a smooth swell over the rear wheels.
	var sections: Array[Vector3] = []
	sections.assign(SPORT_NOSE)
	sections.append_array([Vector3(0.91,0.86,0.58),Vector3(0.97,0.90,1.20),
		Vector3(0.91,0.80,1.66),Vector3(0.72,0.65,1.98)])
	_sculpted_body(s,sections,0.34,paint,distant)
	_box(s,Vector3(0.92,0.08,0.035),Vector3(0,0.43,-2.00),TRIM)
	_box(s,Vector3(1.40,0.09,0.13),Vector3(0,0.39,1.93),TRIM)
	_sport_cabin(s,paint,distant,false)


static func _supercar(s: SurfaceTool, paint: Color, distant: bool) -> void:
	var sections: Array[Vector3] = []
	sections.assign(SUPERCAR_NOSE)
	sections.append_array([Vector3(0.91,0.87,0.53),Vector3(1.02,0.94,1.16),
		Vector3(0.99,0.90,1.56),Vector3(0.91,0.86,1.77),
		Vector3(0.76,0.81,1.93),Vector3(0.54,0.77,2.0)])
	_sculpted_body(s,sections,0.31,paint,distant)
	_cabin(s,"supercar",paint,distant,false)
	_box(s,Vector3(1.73,0.075,0.23),Vector3(0,0.31,-1.98),TRIM)
	_box(s,Vector3(0.99,0.14,0.12),Vector3(0,0.42,1.96),TRIM)
	_box(s,Vector3(0.94,0.045,0.09),Vector3(0,0.85,1.79),TRIM)
	for row in 3:
		_box(s,Vector3(1.07-row*0.06,0.043,0.072),Vector3(0,0.95-row*0.018,1.31+row*0.12),TRIM)
	for side in [-1,1]:
		_quad(s,Vector3(side*0.38,0.36,-2.058),Vector3(side*0.79,0.36,-2.058),
			Vector3(side*0.70,0.49,-2.058),Vector3(side*0.42,0.52,-2.058),Vector3.FORWARD,TRIM)
		_quad(s,Vector3(side*0.94,0.40,0.33),Vector3(side*0.997,0.40,0.93),
			Vector3(side*0.982,0.71,0.97),Vector3(side*0.920,0.57,0.56),Vector3.RIGHT*side,TRIM)
		_box(s,Vector3(0.13,0.085,1.29),Vector3(side*0.87,0.35,-0.04),TRIM)
		_box(s,Vector3(0.12,0.08,0.12),Vector3(side*0.37,0.46,2.06),STEEL)


static func _sculpted_body(s: SurfaceTool, sections: Array[Vector3], sill: float, paint: Color, distant: bool) -> void:
	for i in sections.size()-1:
		var a := sections[i]
		var b := sections[i+1]
		for side in [-1,1]:
			var low_a := Vector3((a.x-0.09)*side,sill,a.z)
			var low_b := Vector3((b.x-0.09)*side,sill,b.z)
			var rail_a := Vector3(a.x*side,a.y-0.13,a.z)
			var rail_b := Vector3(b.x*side,b.y-0.13,b.z)
			var top_a := Vector3((a.x-0.14)*side,a.y,a.z)
			var top_b := Vector3((b.x-0.14)*side,b.y,b.z)
			_quad(s,low_a,low_b,rail_b,rail_a,Vector3.RIGHT*side,paint)
			if i!=3 or distant:
				_quad(s,rail_a,rail_b,top_b,top_a,Vector3.RIGHT*side+Vector3.UP,paint.lightened(0.05))
		if i>=5 or (distant and i<3):
			_quad(s,Vector3(-a.x+0.14,a.y,a.z),Vector3(a.x-0.14,a.y,a.z),
				Vector3(b.x-0.14,b.y,b.z),Vector3(-b.x+0.14,b.y,b.z),Vector3.UP,paint)
	for end in [-1,1]:
		var station := sections[0 if end<0 else sections.size()-1]
		var rail := station.y-0.13
		_quad(s,Vector3(-station.x+0.09,sill,station.z),Vector3(station.x-0.09,sill,station.z),
			Vector3(station.x,rail,station.z),Vector3(-station.x,rail,station.z),Vector3.BACK*end,paint)
		_quad(s,Vector3(-station.x,rail,station.z),Vector3(station.x,rail,station.z),
			Vector3(station.x-0.14,station.y,station.z),Vector3(-station.x+0.14,station.y,station.z),
			Vector3.BACK*end,paint)


static func hood_hinge(style: String) -> Vector3:
	var end: Vector3 = NOSES[style].back()
	return Vector3(0,end.y,end.z)


static func hood_mesh(style: String) -> ArrayMesh:
	if not _hood_meshes.has(style):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nose: Array = NOSES[style]
		var hinge := hood_hinge(style)
		for index in nose.size()-1:
			var a: Vector3 = nose[index]-hinge
			var b: Vector3 = nose[index+1]-hinge
			for side in [-1,1]:
				_quad(s,Vector3(0,a.y+0.022,a.z),Vector3(side*(a.x-0.14),a.y,a.z),
					Vector3(side*(b.x-0.14),b.y,b.z),Vector3(0,b.y+0.022,b.z),Vector3.UP,Color.WHITE)
		s.generate_normals()
		_hood_meshes[style] = s.commit()
	return _hood_meshes[style]


static func supercar_lamp(side: int, front: bool) -> ArrayMesh:
	var key := Vector2i(side,int(front))
	if not _lamp_meshes.has(key):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_supercar_lamp(s,side,front,Color.WHITE)
		s.generate_normals()
		_lamp_meshes[key] = s.commit()
	return _lamp_meshes[key]


static func _append_supercar_lamp(s: SurfaceTool, side: int, front: bool, shade: Color) -> void:
	if front:
		_quad(s,Vector3(side*0.54,0.614,-1.86),Vector3(side*0.75,0.627,-1.82),
			Vector3(side*0.895,0.739,-1.49),Vector3(side*0.789,0.749,-1.50),Vector3.UP+Vector3.FORWARD,shade)
		_quad(s,Vector3(side*0.72,0.652,-1.73),Vector3(side*0.77,0.674,-1.68),
			Vector3(side*0.664,0.691,-1.62),Vector3(side*0.62,0.678,-1.66),Vector3.UP,shade)
	else:
		var band: Array[Vector3] = [Vector3(side*0.20,0.671,2.016),Vector3(side*0.529,0.671,2.016),
			Vector3(side*0.749,0.711,1.946),Vector3(side*0.899,0.761,1.786)]
		for i in band.size()-1:
			var a := band[i]
			var b := band[i+1]
			var outward := Vector3.BACK if i==0 else Vector3.BACK+Vector3.RIGHT*side
			_quad(s,a,b,b+Vector3.UP*0.035,a+Vector3.UP*0.035,outward,shade)


static func _sport_cabin(s: SurfaceTool, paint: Color, windows: bool, glazing_only: bool) -> void:
	# Loft the side glass and roof through the windshield, crown and rear fastback.
	var roof: Array[Vector3] = [Vector3(0.70,0.86,-0.69),Vector3(0.61,1.35,-0.26),
		Vector3(0.57,1.49,0.04),Vector3(0.55,1.46,0.42),Vector3(0.55,1.32,0.75),
		Vector3(0.66,1.02,1.26),Vector3(0.72,0.87,1.46)]
	var belt: Array[Vector3] = [roof[0],Vector3(0.81,0.86,-0.32),Vector3(0.82,0.86,0.04),
		Vector3(0.80,0.88,0.40),Vector3(0.77,0.89,0.76),Vector3(0.72,0.90,1.22),roof[6]]
	for i in roof.size()-1:
		var a := roof[i]
		var b := roof[i+1]
		var glass_section := i==0 or i>=4
		if (glass_section and windows) or (not glass_section and not glazing_only):
			var crown_a := a.y + (0.045 if i>0 else 0.0)
			var crown_b := b.y + (0.045 if i<5 else 0.0)
			var face_color := GLASS if glass_section else paint
			for side in [-1,1]:
				_quad(s,Vector3(0,crown_a,a.z),Vector3(side*a.x,a.y,a.z),
					Vector3(side*b.x,b.y,b.z),Vector3(0,crown_b,b.z),Vector3.UP,face_color)
		if windows:
			for side in [-1,1]:
				var lower_a := belt[i]
				var lower_b := belt[i+1]
				_quad(s,Vector3(side*lower_a.x,lower_a.y,lower_a.z),
					Vector3(side*lower_b.x,lower_b.y,lower_b.z),
					Vector3(side*b.x,b.y,b.z),Vector3(side*a.x,a.y,a.z),Vector3.RIGHT*side,GLASS)
	if not glazing_only:
		for side in [-1,1]:
			var windscreen_top := Vector3(side*0.617,1.35,-0.26)
			var windscreen_base := Vector3(side*0.707,0.86,-0.69)
			_quad(s,windscreen_base-Vector3.BACK*0.023,windscreen_base+Vector3.BACK*0.027,
				windscreen_top+Vector3.BACK*0.027,windscreen_top-Vector3.BACK*0.023,Vector3.RIGHT*side+Vector3.FORWARD,paint)
			var post := Vector3(side*0.557,1.46,0.43)
			var base := Vector3(side*0.806,0.88,0.40)
			_quad(s,base-Vector3.BACK*0.025,base+Vector3.BACK*0.025,
				post+Vector3.BACK*0.025,post-Vector3.BACK*0.025,Vector3.RIGHT*side,TRIM)



static func _offroad(s: SurfaceTool, paint: Color, distant: bool) -> void:
	_shell(s,[Vector3(0.89,0.86,-2.01),Vector3(0.90,0.98,-0.62),
		Vector3(0.90,0.98,0.58),Vector3(0.90,0.98,1.68),Vector3(0.90,0.98,1.94)],0.42,1.68,paint,distant)
	_cabin(s,"offroad",paint,distant,false)
	for side in [-1,1]:
		_box(s,Vector3(0.07,0.08,2.24),Vector3(side*0.68,1.98,0.62),TRIM)
		_box(s,Vector3(0.10,0.16,1.02),Vector3(side*0.90,0.42,0.0),TRIM)
		for z in [-1.25,1.24]:
			_box(s,Vector3(0.16,0.14,0.83),Vector3(side*0.90,0.76,z),TRIM)
	_box(s,Vector3(1.85,0.22,0.14),Vector3(0,0.54,-2.0),TRIM)
	_box(s,Vector3(0.60,0.64,0.17),Vector3(0,0.96,2.02),TRIM)
	_box(s,Vector3(0.36,0.39,0.03),Vector3(0,0.96,2.12),STEEL)


static func _van(s: SurfaceTool, paint: Color, distant: bool) -> void:
	_shell(s,[Vector3(0.84,0.80,-2.0),Vector3(0.89,1.02,-0.72),
		Vector3(0.90,1.02,0.58),Vector3(0.92,1.02,1.88),Vector3(0.92,1.02,2.02)],0.37,1.88,paint,distant)
	_cabin(s,"van",paint,distant,false)
	for side in [-1,1]:
		_box(s,Vector3(0.08,1.10,2.42),Vector3(side*0.88,1.57,0.79),paint)
		_box(s,Vector3(0.03,0.043,1.68),Vector3(side*0.93,1.16,0.95),TRIM)
		_box(s,Vector3(0.82,1.12,0.08),Vector3(side*0.425,1.59,2.0),paint)
		_box(s,Vector3(0.05,0.13,0.033),Vector3(side*0.13,1.31,2.05),TRIM)
	_box(s,Vector3(1.8,0.20,0.13),Vector3(0,0.50,2.03),TRIM)


static func _big_van(s: SurfaceTool, paint: Color, distant: bool) -> void:
	var sections: Array[Vector3] = []
	sections.assign(BIG_VAN_NOSE)
	sections.append_array([Vector3(1.12,1.09,0.48),Vector3(1.12,1.09,2.74),
		Vector3(1.07,1.08,2.98),Vector3(1.02,1.07,3.03)])
	_sculpted_body(s,sections,0.35,paint,distant)
	_cabin(s,"bigvan",paint,distant,false)
	# Tall cargo box with a chamfered cap and split rear doors.
	_box(s,Vector3(2.20,0.14,2.49),Vector3(0,2.41,1.68),paint)
	_box(s,Vector3(2.07,0.095,2.28),Vector3(0,2.506,1.68),paint.lightened(0.06))
	_box(s,Vector3(2.07,1.42,0.12),Vector3(0,1.70,0.44),paint)
	_box(s,Vector3(1.33,0.18,0.095),Vector3(0,0.69,-2.26),TRIM)
	_box(s,Vector3(2.15,0.16,0.18),Vector3(0,0.47,2.95),TRIM)
	for side in [-1,1]:
		_box(s,Vector3(0.095,1.4,2.45),Vector3(side*1.07,1.72,1.68),paint)
		_box(s,Vector3(0.023,0.09,2.45),Vector3(side*1.125,1.08,1.70),TRIM)
		_box(s,Vector3(0.95,1.30,0.11),Vector3(side*0.48,1.72,2.95),paint.lightened(0.03))
		_box(s,Vector3(0.042,0.14,0.035),Vector3(side*0.12,1.42,3.023),STEEL)
		_box(s,Vector3(0.11,0.12,0.21),Vector3(side*1.11,0.52,2.9),TRIM)
	_box(s,Vector3(0.021,1.35,0.025),Vector3(0,1.72,3.015),TRIM)
	_box(s,Vector3(0.36,0.13,0.03),Vector3(0,0.68,3.047),STEEL)


static func _pickup(s: SurfaceTool, paint: Color, distant: bool) -> void:
	_shell(s,[Vector3(0.87,0.82,-2.01),Vector3(0.94,0.95,-0.63),
		Vector3(0.90,0.82,0.58),Vector3(0.94,0.82,2.0)],0.36,0.58,paint,distant)
	_cabin(s,"pickup",paint,distant,false)
	_box(s,Vector3(1.64,0.04,1.42),Vector3(0,0.83,1.28),TRIM)
	for side in [-1,1]:
		_box(s,Vector3(0.15,0.34,1.47),Vector3(side*0.85,0.99,1.27),paint)
		_box(s,Vector3(0.17,0.045,1.48),Vector3(side*0.85,1.17,1.27),TRIM)
	_box(s,Vector3(1.65,0.35,0.11),Vector3(0,0.99,1.98),paint)
	_box(s,Vector3(1.65,0.04,0.12),Vector3(0,1.17,1.98),TRIM)


static func _shell(s: SurfaceTool, sections: Array[Vector3], sill: float, deck: float, paint: Color, distant: bool) -> void:
	for i in sections.size()-1:
		var a := sections[i]
		var b := sections[i+1]
		# Leave an opening behind the shared animated doors and preserve the cabin interior.
		var a_top := 0.63 if i==1 and not distant else a.y
		var b_top := 0.63 if i==1 and not distant else b.y
		for side in [-1,1]:
			_quad(s,Vector3(side*a.x,sill,a.z),Vector3(side*b.x,sill,b.z),
				Vector3(side*b.x,b_top,b.z),Vector3(side*a.x,a_top,a.z),Vector3.RIGHT*side,paint)
		if distant or a.z>=deck:
			_quad(s,Vector3(-a.x,a.y,a.z),Vector3(a.x,a.y,a.z),
				Vector3(b.x,b.y,b.z),Vector3(-b.x,b.y,b.z),Vector3.UP,paint.lightened(0.04))
	var front := sections.front() as Vector3
	var rear := sections.back() as Vector3
	_quad(s,Vector3(-front.x,sill,front.z),Vector3(front.x,sill,front.z),
		Vector3(front.x,front.y,front.z),Vector3(-front.x,front.y,front.z),Vector3.FORWARD,paint)
	_quad(s,Vector3(-rear.x,sill,rear.z),Vector3(rear.x,sill,rear.z),
		Vector3(rear.x,rear.y,rear.z),Vector3(-rear.x,rear.y,rear.z),Vector3.BACK,paint)


static func glass_mesh_for(style: String) -> ArrayMesh:
	if not _glass_meshes.has(style):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		if style=="sport":
			_sport_cabin(surface,Color.WHITE,true,true)
		else:
			_cabin(surface,style,Color.WHITE,true,true)
		surface.generate_normals()
		_glass_meshes[style] = surface.commit()
	return _glass_meshes[style]


static func glass_material() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.44,0.65,0.74,0.26)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glass.roughness = 0.16
	return _glass


static func _cabin(s: SurfaceTool, style: String, paint: Color, windows: bool, glazing_only: bool) -> void:
	var profile: Array = CABINS[style]
	var base_width: float = profile[0]
	var roof_width: float = profile[1]
	var belt: float = profile[2]
	var roof: float = profile[3]
	var front_base: float = profile[4]
	var front_top: float = profile[5]
	var rear_top: float = profile[6]
	var rear_base: float = profile[7]
	if windows:
		if style!="van":
			for side in [-1,1]:
				_quad(s,Vector3(side*base_width,belt,front_base),Vector3(side*base_width,belt,rear_base),
					Vector3(side*roof_width,roof,rear_top),Vector3(side*roof_width,roof,front_top),Vector3.RIGHT*side,GLASS)
			_quad(s,Vector3(-base_width,belt,rear_base),Vector3(base_width,belt,rear_base),
				Vector3(roof_width,roof,rear_top),Vector3(-roof_width,roof,rear_top),Vector3.BACK,GLASS)
		else:
			for side in [-1,1]:
				_quad(s,Vector3(side*base_width,belt,front_base),Vector3(side*base_width,belt,-0.43),
					Vector3(side*roof_width,roof,-0.43),Vector3(side*roof_width,roof,front_top),Vector3.RIGHT*side,GLASS)
		_quad(s,Vector3(-base_width,belt,front_base),Vector3(base_width,belt,front_base),
			Vector3(roof_width,roof,front_top),Vector3(-roof_width,roof,front_top),Vector3.FORWARD,GLASS.lightened(0.10))
	if not glazing_only:
		_box(s,Vector3(roof_width*2+0.03,0.047 if style=="supercar" else 0.069,rear_top-front_top+0.05),
			Vector3(0,roof,(front_top+rear_top)*0.5),paint)
		for side in [-1,1]:
			var top := Vector3(side*roof_width,roof,front_top)
			var bottom := Vector3(side*base_width,belt,front_base)
			_quad(s,bottom-Vector3.BACK*0.035,bottom+Vector3.BACK*0.035,
				top+Vector3.BACK*0.035,top-Vector3.BACK*0.035,Vector3.RIGHT*side+Vector3.FORWARD,paint)


static func _box(s: SurfaceTool, size: Vector3, at: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index in indices:
		s.set_smooth_group(-1)
		s.set_color(color)
		s.add_vertex(at+arrays[Mesh.ARRAY_VERTEX][index])


static func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, color: Color) -> void:
	s.set_smooth_group(-1)
	s.set_color(color)
	var facing := (c-a).cross(b-a)+(d-a).cross(c-a)
	var vertices := [a,b,c,a,c,d] if facing.dot(outward)>0 else [a,c,b,a,d,c]
	for vertex: Vector3 in vertices:
		s.add_vertex(vertex)


static func material() -> StandardMaterial3D:
	if _finish == null:
		_finish = StandardMaterial3D.new()
		_finish.vertex_color_use_as_albedo = true
		_finish.vertex_color_is_srgb = true
		_finish.roughness = 0.63
		_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _finish

