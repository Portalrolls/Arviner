extends CharacterBody3D

@export var walk_speed := 3.2
@export var sprint_speed := 5.1
@export var acceleration := 12.0
@export var mouse_sensitivity := 0.0017
@export var gravity := 18.0
@export var max_health := 100.0

var health := 100.0
var pitch := 0.0
var bob_time := 0.0
var grenade_count := 3
var bandages := 3
var bleeding := false
var bleed_clock := 0.0
var bleed_rate := 1.4
var injured_zone := "TORSO"
var xray_debug := false
var head: Node3D
var camera: Camera3D
var weapon: Variant
var hud: Variant

func _ready() -> void:
	add_to_group("player")
	health = max_health
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.75
	capsule.shape = shape
	capsule.position.y = 0.88
	add_child(capsule)
	head = Node3D.new()
	head.position = Vector3(0, 1.58, 0)
	add_child(head)
	camera = Camera3D.new()
	head.add_child(camera)
	camera.current = true
	camera.fov = 92.0
	camera.near = 0.045
	camera.far = 500.0
	weapon = preload("res://scripts/weapon.gd").new()
	camera.add_child(weapon)
	weapon.position = Vector3(0.28, -0.27, -0.48)
	weapon.set_camera(camera)
	add_child(preload("res://scripts/bodycam_overlay.gd").new())
	hud = preload("res://scripts/hud.gd").new()
	add_child(hud)
	weapon.ammo_changed.connect(hud.set_ammo)
	weapon.weapon_event.connect(hud.set_status)
	weapon.weapon_changed.connect(hud.set_weapon)
	weapon.hit_confirmed.connect(hud.show_hit_marker)
	hud.set_health(health, max_health)
	hud.set_grenades(grenade_count)
	hud.set_bandages(bandages)
	hud.set_bleeding(false, injured_zone)

func _process(_delta: float) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("fire") and weapon.is_automatic():
		weapon.fire()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-88), deg_to_rad(88))
		head.rotation.x = pitch
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("fire") and not weapon.is_automatic():
		weapon.fire()
	if event.is_action_pressed("reload"):
		weapon.reload()
	if event.is_action_pressed("inspect"):
		weapon.inspect()
	if event.is_action_pressed("slot_1"):
		weapon.select_slot(0)
	if event.is_action_pressed("slot_2"):
		weapon.select_slot(1)
	if event.is_action_pressed("slot_3"):
		weapon.select_slot(2)
	if event.is_action_pressed("slot_4"):
		weapon.select_slot(3)
	if event.is_action_pressed("slot_5"):
		weapon.select_slot(4)
	if event.is_action_pressed("throw_grenade"):
		throw_grenade()
	if event.is_action_pressed("bandage"):
		apply_bandage()
	if event.is_action_pressed("melee"):
		weapon.select_slot(4)
		weapon.fire()
	if event.is_action_pressed("xray_toggle"):
		xray_debug = not xray_debug
		for target in get_tree().get_nodes_in_group("damageable"):
			var rig = target.get_node_or_null("XRayRig")
			if rig:
				rig.reveal(4.0 if xray_debug else 0.05)
		hud.set_status("X-RAY DEBUG" if xray_debug else "X-RAY OFF")

func _physics_process(delta: float) -> void:
	if bleeding:
		bleed_clock += delta
		if bleed_clock >= 1.0:
			bleed_clock = 0.0
			health = maxf(0.0, health - bleed_rate)
			hud.set_health(health, max_health)
			if health <= 0.0:
				_die()
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var sprinting := Input.is_action_pressed("sprint") and input_dir.length() > 0.1
	var target_speed := sprint_speed if sprinting else walk_speed
	var target_velocity := direction * target_speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = minf(velocity.y, 0.0)
	move_and_slide()
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horizontal_speed > 0.15:
		bob_time += delta * (13.0 if sprinting else 8.0)
		var amplitude := 0.022 if sprinting else 0.010
		head.position.y = 1.58 + sin(bob_time) * amplitude
		head.rotation.z = lerpf(head.rotation.z, sin(bob_time * 0.5) * (0.012 if sprinting else 0.006), delta * 8.0)
	else:
		head.position.y = lerpf(head.position.y, 1.58, delta * 8.0)
		head.rotation.z = lerpf(head.rotation.z, 0.0, delta * 8.0)
	if weapon and weapon.has_method("set_motion"):
		weapon.set_motion(horizontal_speed, sprinting, delta)

func take_damage(amount: float, zone: String = "TORSO") -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	injured_zone = zone
	bleeding = true
	bleed_rate = 1.4 if zone == "ARM" or zone == "LEG" else 2.0
	hud.set_health(health, max_health)
	hud.set_bleeding(true, injured_zone)
	hud.flash_damage()
	if health <= 0.0:
		_die()

func _die() -> void:
	health = 0.0
	hud.set_health(health, max_health)
	weapon.weapon_event.emit("INCAPACITATED")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_physics_process(false)
	set_process(false)

func apply_bandage() -> void:
	if bandages <= 0:
		weapon.weapon_event.emit("NO BANDAGES")
		return
	if not bleeding and health >= max_health:
		weapon.weapon_event.emit("NO TREATMENT NEEDED")
		return
	bandages -= 1
	bleeding = false
	bleed_clock = 0.0
	health = minf(max_health, health + 24.0)
	hud.set_health(health, max_health)
	hud.set_bandages(bandages)
	hud.set_bleeding(false, injured_zone)
	weapon.play_medical_animation()
	weapon.weapon_event.emit("WOUND DRESSED  /  " + injured_zone)

func throw_grenade() -> void:
	if grenade_count <= 0:
		weapon.weapon_event.emit("NO GRENADES")
		return
	grenade_count -= 1
	hud.set_grenades(grenade_count)
	var grenade = preload("res://scripts/grenade.gd").new()
	get_tree().current_scene.add_child(grenade)
	grenade.global_position = camera.global_position - camera.global_transform.basis.z * 0.7
	grenade.linear_velocity = -camera.global_transform.basis.z * 13.0 + Vector3.UP * 3.2
	weapon.weapon_event.emit("GRENADE OUT")
