class_name ExplosionFX
extends Node3D

var flash_material: ShaderMaterial
var flash_mesh: MeshInstance3D
var light: OmniLight3D

static func spawn(parent: Node, world_position: Vector3) -> void:
	var effect := ExplosionFX.new()
	parent.add_child(effect)
	effect.global_position = world_position

func _ready() -> void:
	flash_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	flash_mesh.mesh = sphere
	flash_material = ShaderMaterial.new()
	flash_material.shader = load("res://shaders/explosion_flash.gdshader")
	flash_mesh.material_override = flash_material
	flash_mesh.scale = Vector3.ONE * 0.1
	add_child(flash_mesh)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.42, 0.16)
	light.light_energy = 7.0
	light.omni_range = 14.0
	add_child(light)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.0
	ring.mesh = torus
	ring.position.y = -0.5
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.42, 0.16, 0.72)
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.25, 0.08)
	ring.material_override = ring_mat
	ring.scale = Vector3.ONE * 0.1
	add_child(ring)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash_mesh, "scale", Vector3.ONE * 5.5, 0.34)
	tween.tween_property(ring, "scale", Vector3(7.5, 0.15, 7.5), 0.42)
	tween.tween_property(light, "light_energy", 0.0, 0.4)
	tween.tween_method(func(value: float): flash_material.set_shader_parameter("age", value), 0.0, 1.0, 0.36)
	tween.chain().tween_callback(queue_free)
