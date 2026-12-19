extends StaticBody3D

@export var max_health := 100.0
var health := 100.0
var visual: MeshInstance3D
var visual_material: StandardMaterial3D
var xray: Node3D

func _ready() -> void:
	health = max_health
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)
	visual = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.34
	mesh.height = 1.7
	visual.mesh = mesh
	visual.position.y = 0.85
	visual_material = StandardMaterial3D.new()
	visual_material.albedo_color = Color(0.25, 0.28, 0.27)
	visual_material.roughness = 0.9
	visual.material_override = visual_material
	add_child(visual)
	xray = preload("res://scripts/xray_rig.gd").new()
	xray.name = "XRayRig"
	add_child(xray)
	add_to_group("damageable")

func take_hit(amount: float, hit_position: Vector3) -> Dictionary:
	var local_hit := to_local(hit_position)
	var headshot := local_hit.y > 1.42
	var final_damage := amount
	if headshot:
		final_damage *= 1.7
	elif local_hit.y < 0.48:
		final_damage *= 0.85
	take_damage(final_damage)
	xray.reveal(2.6)
	var killed := health <= 0.0
	return {"headshot": headshot, "killed": killed}

func take_damage(amount: float) -> void:
	health = maxf(0.0, health - amount)
	if visual:
		visual_material.albedo_color = Color(0.5, 0.12, 0.08) if health > 0 else Color(0.06, 0.06, 0.06)
	if health <= 0.0:
		queue_free()
