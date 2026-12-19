extends CharacterBody3D

@export var walk_speed := 3.2
@export var sprint_speed := 5.1
@export var acceleration := 12.0
@export var mouse_sensitivity := 0.0017
@export var gravity := 18.0

var pitch := 0.0
var bob_time := 0.0
var base_camera_position := Vector3(0, 0.62, 0)

@onready var head: Node3D = Node3D.new()
@onready var camera: Camera3D = Camera3D.new()
@onready var weapon = preload("res://scripts/weapon.gd").new()

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	add_child(head)
	head.position = Vector3(0, 0.62, 0)
	head.add_child(camera)
	camera.current = true
	camera.fov = 92.0
	camera.near = 0.045
	camera.far = 500.0
	camera.position = Vector3.ZERO
	camera.add_child(weapon)
	weapon.position = Vector3(0.28, -0.27, -0.48)
	_build_weapon_placeholder()

func _build_weapon_placeholder() -> void:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.12, 0.13, 0.52)
	body.mesh = mesh
	body.position = Vector3(0.0, -0.02, -0.16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.075, 0.085, 0.09)
	mat.metallic = 0.72
	mat.roughness = 0.34
	body.material_override = mat
	weapon.add_child(body)
	var overlay = preload("res://scripts/bodycam_overlay.gd").new()
	add_child(overlay)
	var hud = preload("res://scripts/hud.gd").new()
	add_child(hud)
	weapon.ammo_changed.connect(hud.set_ammo)
	weapon.weapon_event.connect(hud.set_status)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-88), deg_to_rad(88))
		head.rotation.x = pitch
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("fire"):
		weapon.fire()
	if event.is_action_pressed("reload"):
		weapon.reload()
	if event.is_action_pressed("inspect"):
		weapon.inspect()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = minf(velocity.y, 0.0)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var target_speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	var target_velocity := direction * target_speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	move_and_slide()
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horizontal_speed > 0.15:
		bob_time += delta * (10.0 if target_speed == sprint_speed else 7.0)
		var amount := 0.012 if target_speed == sprint_speed else 0.006
		head.position.y = 0.62 + sin(bob_time) * amount
	else:
		head.position.y = lerpf(head.position.y, 0.62, delta * 8.0)
