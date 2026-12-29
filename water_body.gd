extends Node3D
## Tiefes Wasser zum Schwimmen und Tauchen: ein Kasten voll Wasser, Ursprung mitten auf dem Grund. Becken, See oder Meer
## sind dasselbe, nur größer. Wände und Grund baut, wer das Wasser hinstellt. Gleiche Schnittstelle wie swimming_pool.gd.

const Props := preload("res://prop_mesh.gd")
var dimensions := Vector2.ZERO
var surface := 1.0
## So weit über der Oberfläche gilt man noch als „im Wasser“ (fürs Hineinfallen). Unter niedrigen Decken kleiner stellen.
var above := 5.0


func build(size: Vector3, tint := Color("#1f6f86")) -> void:
	dimensions = Vector2(size.x,size.z)
	surface = size.y
	add_to_group("swimming_pool")
	var plane := PlaneMesh.new()
	plane.size = dimensions
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://water_surface.gdshader")
	paint.set_shader_parameter("tint",tint)
	var sheet := MeshInstance3D.new()
	sheet.mesh = plane
	sheet.material_override = paint
	sheet.position.y = surface
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


func overlaps(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x)<dimensions.x*0.5 and absf(local.z)<dimensions.y*0.5 and local.y>-0.6 and local.y<surface+above
