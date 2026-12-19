extends CharacterBody3D

@export var attack_range := 16.0
@export var attack_interval := 1.25
@export var damage := 6.0
@export var move_speed := 1.8
var cooldown := 2.0
var visual: MeshInstance3D
var visual_material: StandardMaterial3D
var muzzle: OmniLight3D
var xray: Node3D
var health := 100.0
var gravity := 18.0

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

func _physics_process(delta: float) -> void:
	cooldown -= delta
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player = players[0]
	var offset: Vector3 = player.global_position - global_position
	var distance := offset.length()
	if distance > 2.4 and distance < attack_range:
		var direction := offset.normalized()
		velocity.x = move_toward(velocity.x, direction.x * move_speed, delta * 4.0)
		velocity.z = move_toward(velocity.z, direction.z * move_speed, delta * 4.0)
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)
	else:
		velocity.x = move_toward(velocity.x, 0.0, delta * 5.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 5.0)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if distance <= attack_range and cooldown <= 0.0:
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.2, player.global_position + Vector3.UP * 1.1)
		query.exclude = [get_rid()]
		var sight := get_world_3d().direct_space_state.intersect_ray(query)
		if sight and sight.collider == player:
			var zone := "TORSO"
			var hit_cycle := int(Time.get_ticks_msec() / 1200) % 3
			if hit_cycle == 0:
				zone = "ARM"
			elif hit_cycle == 1:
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
