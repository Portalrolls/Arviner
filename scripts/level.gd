extends Node3D

func _ready() -> void:
	_make_ground()
	var map_name := SessionState.selected_map
	match map_name:
		"WAREHOUSE":
			_build_warehouse()
		"URBAN BLOCK":
			_build_urban()
		_:
			_build_rig()
	_add_light(Vector3(0, 7, -4), Color(0.78, 0.86, 1.0), 2.2)
	_add_light(Vector3(-14, 5, 9), Color(1.0, 0.58, 0.31), 1.3)

func _build_rig() -> void:
	_make_wall(Vector3(0, 1.5, -18), Vector3(42, 3, 0.7))
	_make_wall(Vector3(-21, 1.5, 0), Vector3(0.7, 3, 38))
	_make_wall(Vector3(21, 1.5, 0), Vector3(0.7, 3, 38))
	for i in range(7):
		_make_cover(Vector3(-13 + i * 4.3, 0.65, -5 - (i % 2) * 5), Vector3(2.2, 1.3, 0.65))
	for i in range(5):
		var target := preload("res://scripts/target.gd").new()
		target.position = Vector3(-10 + i * 5, 0, -13)
		add_child(target)
	_spawn_bots([Vector3(-15, 0, -9), Vector3(15, 0, -9), Vector3(0, 0, -16)])

func _build_warehouse() -> void:
	_make_wall(Vector3(0, 4, -24), Vector3(52, 8, 0.8))
	_make_wall(Vector3(-26, 4, 0), Vector3(0.8, 8, 48))
	_make_wall(Vector3(26, 4, 0), Vector3(0.8, 8, 48))
	for row in range(3):
		for col in range(4):
			var color := Color(0.22, 0.28, 0.29) if (row + col) % 2 == 0 else Color(0.32, 0.24, 0.17)
			_make_box(Vector3(-15 + col * 10, 1.25 + row * 0.1, -12 + row * 10), Vector3(6.5, 2.5, 3.2), color, 0.48)
	for i in range(5):
		_make_light_strip(Vector3(-18 + i * 9, 7.6, -8), Color(0.72, 0.84, 1.0))
	_spawn_bots([Vector3(-18, 0, -18), Vector3(17, 0, -16), Vector3(0, 0, -20)])

func _build_urban() -> void:
	_make_wall(Vector3(-18, 4, -13), Vector3(14, 8, 12))
	_make_wall(Vector3(18, 4, -16), Vector3(14, 8, 16))
	_make_wall(Vector3(-18, 4, 15), Vector3(14, 8, 12))
	_make_wall(Vector3(18, 4, 16), Vector3(14, 8, 12))
	for i in range(6):
		_make_cover(Vector3(-12 + i * 4.8, 0.55, -1.5 if i % 2 == 0 else 5.0), Vector3(1.8, 1.1, 0.7))
	_make_box(Vector3(0, 0.65, -12), Vector3(3.2, 1.3, 1.2), Color(0.17, 0.2, 0.2), 0.72)
	_spawn_bots([Vector3(-7, 0, -16), Vector3(11, 0, 12), Vector3(16, 0, -3)])

func _spawn_bots(points: Array) -> void:
	var count := points.size()
	if SessionState.selected_mode == "PRACTICE":
		count = mini(1, count)
	for i in range(count):
		var enemy = preload("res://scripts/enemy.gd").new()
		enemy.position = points[i]
		add_child(enemy)

func _make_ground() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 90)
	mesh.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/world_surface.gdshader")
	mat.set_shader_parameter("concrete_tint", Color(0.22, 0.23, 0.22, 1))
	mat.set_shader_parameter("roughness_base", 0.92)
	mesh.material_override = mat
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(90, 0.2, 90)
	collision.shape = box
	collision.position.y = -0.1
	body.add_child(collision)

func _make_wall(pos: Vector3, size: Vector3) -> void:
	_make_box(pos, size, Color(0.16, 0.18, 0.18), 0.88)

func _make_cover(pos: Vector3, size: Vector3) -> void:
	_make_box(pos, size, Color(0.24, 0.25, 0.23), 0.78)

func _make_box(pos: Vector3, size: Vector3, color: Color, roughness: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = 0.12
	mesh.material_override = mat
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)

func _make_light_strip(pos: Vector3, color: Color) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = 2.0
	light.omni_range = 12.0
	add_child(light)

func _add_light(pos: Vector3, color: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 18
	light.shadow_enabled = true
	add_child(light)
