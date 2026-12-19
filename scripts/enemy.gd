extends StaticBody3D

@export var attack_range := 16.0
@export var attack_interval := 1.25
@export var damage := 6.0
var cooldown := 2.0
var visual: MeshInstance3D
var visual_material: StandardMaterial3D
var muzzle: OmniLight3D
var xray: Node3D
var health := 100.0

func _ready() -> void:
	add_to_group("damageable")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.65
	shape.shape = capsule
	shape.position.y = 0.82
	add_child(shape)
	visual = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.32
	mesh.height = 1.65
	visual.mesh = mesh
	visual.position.y = 0.82
	visual_material = StandardMaterial3D.new()
	visual_material.albedo_color = Color(0.12, 0.15, 0.16)
	visual_material.roughness = 0.88
	visual.material_override = visual_material
	add_child(visual)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.19
	head_mesh.height = 0.38
	head.mesh = head_mesh
	head.position.y = 1.72
	head.material_override = visual_material
	add_child(head)
	xray = preload("res://scripts/xray_rig.gd").new()
	xray.name = "XRayRig"
	add_child(xray)
	muzzle = OmniLight3D.new()
	muzzle.light_color = Color(1.0, 0.28, 0.12)
	muzzle.light_energy = 0.0
	muzzle.omni_range = 2.0
	muzzle.position = Vector3(0.2, 1.2, -0.35)
	add_child(muzzle)

func _process(delta: float) -> void:
	cooldown -= delta
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player = players[0]
	var distance := global_position.distance_to(player.global_position)
	if distance <= attack_range and cooldown <= 0.0 and player.has_method("take_damage"):
		var zone := "TORSO"
		if int(Time.get_ticks_msec() / 1200) % 3 == 0:
			zone = "ARM"
		elif int(Time.get_ticks_msec() / 1200) % 3 == 1:
			zone = "LEG"
		player.take_damage(damage, zone)
		cooldown = attack_interval
		muzzle.light_energy = 2.0
		var tween := create_tween()
		tween.tween_property(muzzle, "light_energy", 0.0, 0.12)

func take_hit(amount: float, hit_position: Vector3) -> void:
	var local_hit := to_local(hit_position)
	var multiplier := 1.65 if local_hit.y > 1.42 else 1.0
	take_damage(amount * multiplier)
	xray.reveal(2.8)
	if local_hit.y > 1.42:
		visual_material.albedo_color = Color(0.65, 0.22, 0.12)

func take_damage(amount: float) -> void:
	health = maxf(0.0, health - amount)
	if visual and health > 0.0:
		visual_material.albedo_color = Color(0.55, 0.12, 0.08)
	if health <= 0.0:
		queue_free()
