extends Node3D

var hide_timer: Timer

func _ready() -> void:
	visible = false
	_build_skeleton()
	hide_timer = Timer.new()
	hide_timer.one_shot = true
	hide_timer.timeout.connect(func(): visible = false)
	add_child(hide_timer)

func _build_skeleton() -> void:
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/xray_skeleton.gdshader")
	_bone(Vector3(0, 1.55, 0), Vector3(0, 1.12, 0), 0.045, glow)
	_bone(Vector3(0, 1.12, 0), Vector3(0, 0.72, 0), 0.055, glow)
	_bone(Vector3(0, 1.12, 0), Vector3(-0.25, 1.0, 0), 0.035, glow)
	_bone(Vector3(-0.25, 1.0, 0), Vector3(-0.34, 0.62, 0), 0.03, glow)
	_bone(Vector3(0, 1.12, 0), Vector3(0.25, 1.0, 0), 0.035, glow)
	_bone(Vector3(0.25, 1.0, 0), Vector3(0.34, 0.62, 0), 0.03, glow)
	_bone(Vector3(0, 0.72, 0), Vector3(-0.14, 0.34, 0), 0.04, glow)
	_bone(Vector3(-0.14, 0.34, 0), Vector3(-0.16, 0.06, 0), 0.035, glow)
	_bone(Vector3(0, 0.72, 0), Vector3(0.14, 0.34, 0), 0.04, glow)
	_bone(Vector3(0.14, 0.34, 0), Vector3(0.16, 0.06, 0), 0.035, glow)
	_joint(Vector3(0, 1.75, 0), 0.11, glow)
	_joint(Vector3(0, 1.12, 0), 0.07, glow)
	_joint(Vector3(0, 0.72, 0), 0.07, glow)

func _bone(a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius * 0.72
	cylinder.bottom_radius = radius
	cylinder.height = a.distance_to(b)
	mesh.mesh = cylinder
	mesh.position = (a + b) * 0.5
	mesh.look_at_from_position(mesh.position, b, Vector3.UP)
	mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mesh.material_override = material
	add_child(mesh)

func _joint(pos: Vector3, radius: float, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	mesh.mesh = sphere
	mesh.position = pos
	mesh.material_override = material
	add_child(mesh)

func reveal(seconds: float = 2.6) -> void:
	visible = true
	hide_timer.start(seconds)
