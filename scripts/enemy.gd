extends StaticBody3D

@export var attack_range := 16.0
@export var attack_interval := 1.25
@export var damage := 6.0
var cooldown := 2.0
var visual: MeshInstance3D
var visual_material: StandardMaterial3D
var muzzle: OmniLight3D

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
		player.take_damage(damage)
		cooldown = attack_interval
		muzzle.light_energy = 2.0
		var tween := create_tween()
		tween.tween_property(muzzle, "light_energy", 0.0, 0.12)

func take_damage(amount: float) -> void:
	if visual:
		visual_material.albedo_color = Color(0.55, 0.12, 0.08)
	health -= amount
	if health <= 0.0:
		queue_free()

var health := 100.0
