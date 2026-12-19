extends RigidBody3D

var fuse := 2.7
var exploded := false

func _ready() -> void:
	mass = 0.42
	gravity_scale = 1.0
	continuous_cd = true
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.105
	sphere.height = 0.21
	mesh.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.12, 0.16, 0.13)
	material.metallic = 0.65
	material.roughness = 0.38
	mesh.material_override = material
	add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.105
	collision.shape = shape
	add_child(collision)
	var timer := get_tree().create_timer(fuse)
	timer.timeout.connect(_explode)

func _explode() -> void:
	if exploded:
		return
	exploded = true
	var center := global_position
	var effect = preload("res://scripts/explosion_fx.gd").new()
	get_tree().current_scene.add_child(effect)
	effect.global_position = center
	var query := SphereShape3D.new()
	query.radius = 7.5
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = query
	params.transform = Transform3D(Basis(), center)
	params.collide_with_bodies = true
	var results := get_world_3d().direct_space_state.intersect_shape(params, 48)
	var damaged := {}
	for result in results:
		var collider = result.collider
		if collider and collider.has_method("take_damage") and not damaged.has(collider.get_instance_id()):
			damaged[collider.get_instance_id()] = true
			var distance := center.distance_to(collider.global_position)
			collider.take_damage(120.0 * clampf(1.0 - distance / 7.5, 0.0, 1.0))
	queue_free()
