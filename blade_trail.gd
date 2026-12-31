extends MeshInstance3D
## Schweif hinter Klinge oder Schläger: ein Band aus den letzten Lagen der Waffe, dazwischen rund gerechnet.

const LIFE := 0.13
const FINE := 4
static var _paint: StandardMaterial3D
static var _glass: StandardMaterial3D
var _past := []
var _mesh := ImmediateMesh.new()


func _init(on_glass := false) -> void:
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 4.0
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.vertex_color_use_as_albedo = true
		_paint.disable_receive_shadows = true
	material_override = _paint
	if on_glass:
		# Die Ich-Ansicht malt auf durchsichtigen Grund, dort zählt nur Deckkraft.
		if not _glass:
			_glass = _paint.duplicate()
			_glass.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		material_override = _glass
	set_meta("detail",true)


## foot und tip im Raum dieses Knotens.
func feed(delta: float, foot: Vector3, tip: Vector3, hot: bool, sharp: bool) -> void:
	for row in _past:
		row[2] += delta
	while not _past.is_empty() and _past[0][2]>LIFE:
		_past.pop_front()
	if hot:
		_past.append([foot,tip,0.0])
	_mesh.clear_surfaces()
	if _past.size()<2:
		return
	var tint := Color("#dff1ff") if sharp else Color("#c9c0ae")
	var strong := 0.62 if sharp else 0.22
	if material_override==_glass:
		# Doppelt verrechnete Deckkraft der Ich-Ansicht ausgleichen.
		strong = 0.95 if sharp else 0.45
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _past.size()-1:
		var a: Array = _past[maxi(0,i-1)]
		var b: Array = _past[i]
		var c: Array = _past[i+1]
		var d: Array = _past[mini(_past.size()-1,i+2)]
		for step in FINE+(1 if i==_past.size()-2 else 0):
			var t := float(step)/FINE
			var fade := 1.0-lerpf(b[2],c[2],t)/LIFE
			_mesh.surface_set_color(Color(tint,0.0))
			_mesh.surface_add_vertex(b[0].cubic_interpolate(c[0],a[0],d[0],t))
			_mesh.surface_set_color(Color(tint,strong*(fade if material_override==_glass else fade*fade)))
			_mesh.surface_add_vertex(b[1].cubic_interpolate(c[1],a[1],d[1],t))
	_mesh.surface_end()
