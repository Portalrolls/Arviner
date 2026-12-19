extends Node3D

func _ready() -> void:
	_make_ground()
	_make_wall(Vector3(0, 1.5, -18), Vector3(42, 3, 0.7))
	_make_wall(Vector3(-21, 1.5, 0), Vector3(0.7, 3, 38))
	_make_wall(Vector3(21, 1.5, 0), Vector3(0.7, 3, 38))
	for i in range(7):
		_make_cover(Vector3(-13 + i * 4.3, 0.65, -5 - (i % 2) * 5), Vector3(2.2, 1.3, 0.65))
	for i in range(5):
		var target := preload("res://scripts/target.gd").new()
		target.position = Vector3(-10 + i * 5, 0, -13)
		add_child(target)
	for position in [Vector3(-15, 0, -9), Vector3(15, 0, -9), Vector3(0, 0, -16)]:
		var enemy = preload("res://scripts/enemy.gd").new()
		enemy.position = position
		add_child(enemy)
	_add_light(Vector3(0, 7, -4), Color(0.78, 0.86, 1.0), 2.2)
	_add_light(Vector3(-14, 5, 9), Color(1.0, 0.58, 0.31), 1.3)

func _make_ground() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 90)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.23, 0.22)
	mat.roughness = 0.96
	mat.uv1_scale = Vector3(12, 12, 1)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	var texture := NoiseTexture2D.new()
	texture.noise = noise
	texture.width = 256
	texture.height = 256
	mat.albedo_texture = texture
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

func _add_light(pos: Vector3, color: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 18
	light.shadow_enabled = true
	add_child(light)
