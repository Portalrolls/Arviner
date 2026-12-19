extends StaticBody3D
## Thin, breakable glass pane. Collision and visual disappear together; shards are physics bodies.

var panel_size := Vector2(3.0, 1.2)
var broken := false


func setup(size: Vector2) -> void:
	panel_size = size
	collision_layer = 1
	collision_mask = 0
	set_meta("surface", "glass")

	var pane_mesh := BoxMesh.new()
	pane_mesh.size = Vector3(size.x, size.y, 0.035)
	var visual := MeshInstance3D.new()
	visual.name = "GlassSurface"
	visual.mesh = pane_mesh
	visual.material_override = Gfx.shader_mat("res://shaders/glass_surface.gdshader")
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)

	var collision := CollisionShape3D.new()
	collision.name = "GlassCollision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y, 0.04)
	collision.shape = shape
	add_child(collision)


func break_glass(hit_position: Vector3, normal: Vector3, direction: Vector3) -> void:
	if broken:
		return
	broken = true
	FX.shatter_glass(global_transform, hit_position, normal, direction, panel_size)
	queue_free()
