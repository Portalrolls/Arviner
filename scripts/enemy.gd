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
var hit_flash_time := 0.0
var knockback := Vector3.ZERO
var dead := false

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
	if dead:
		return
	cooldown -= delta
	if hit_flash_time > 0.0:
		hit_flash_time -= delta
		if hit_flash_time <= 0.0:
			visual_material.albedo_color = Color(0.12, 0.15, 0.16)
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player = players[0]
	var offset: Vector3 = player.global_position - global_position
	var distance := offset.length()
	if distance > 2.4 and distance < attack_range:
		var direction := offset.normalized()
		velocity.x = move_toward(velocity.x, direction.x * move_speed + knockback.x, delta * 4.0)
		velocity.z = move_toward(velocity.z, direction.z * move_speed + knockback.z, delta * 4.0)
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)
	else:
		velocity.x = move_toward(velocity.x, knockback.x, delta * 5.0)
		velocity.z = move_toward(velocity.z, knockback.z, delta * 5.0)
	knockback = knockback.move_toward(Vector3.ZERO, delta * 8.0)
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

func take_hit(amount: float, hit_position: Vector3) -> Dictionary:
	if dead:
		return {"headshot": false, "killed": false}
	var local_hit := to_local(hit_position)
	var headshot := local_hit.y > 1.42
	var final_damage := amount * (1.65 if headshot else 1.0)
	var direction := (global_position - hit_position).normalized()
	knockback += Vector3(direction.x, 0.0, direction.z) * 2.2
	take_damage(final_damage)
	xray.reveal(2.8)
	hit_flash_time = 0.12
	visual_material.albedo_color = Color(0.9, 0.72, 0.58) if headshot else Color(0.72, 0.2, 0.12)
	var killed := health <= 0.0
	if killed:
		_die()
	return {"headshot": headshot, "killed": killed}

func take_damage(amount: float) -> void:
	if dead:
		return
	health = maxf(0.0, health - amount)

func _die() -> void:
	if dead:
		return
	dead = true
	velocity = Vector3.ZERO
	for child in get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled", true)
	var tween := create_tween()
	tween.tween_property(visual, "rotation:z", deg_to_rad(82), 0.28).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(visual, "position:y", 0.42, 0.28)
	tween.tween_interval(1.0)
	tween.tween_callback(queue_free)
