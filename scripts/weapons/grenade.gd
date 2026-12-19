class_name Grenade
extends RigidBody3D

var attacker: Node
var fuse := 2.4
var _beep := 0.0


static func spawn(parent: Node, pos: Vector3, vel: Vector3, who: Node) -> Grenade:
	var g := Grenade.new()
	g.attacker = who
	parent.add_child(g)
	g.global_position = pos
	g.linear_velocity = vel
	g.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	return g


func _ready() -> void:
	mass = 0.4
	collision_layer = 0
	collision_mask = 1
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 3
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	pm.friction = 0.7
	physics_material_override = pm
	var grenade_path := "res://assets/models/polyhaven/stick_grenade/model.gltf"
	if ResourceLoader.exists(grenade_path):
		var packed := load(grenade_path) as PackedScene
		if packed:
			var visual := packed.instantiate() as Node3D
			if visual:
				visual.name = "PolyHavenStickGrenade"
				visual.position.y = 0.16
				add_child(visual)
				var cs := CollisionShape3D.new()
				var sh := CapsuleShape3D.new()
				sh.radius = 0.04
				sh.height = 0.36
				cs.shape = sh
				cs.position.y = 0.16
				add_child(cs)
			else:
				_add_fallback_visual()
		else:
			_add_fallback_visual()
	else:
		_add_fallback_visual()
	body_entered.connect(func(_b): Sfx.play_at("grenade_bounce", global_position, -6.0, 0.1, 20.0, 4.0))


func _add_fallback_visual() -> void:
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.045
	cs.shape = sh
	add_child(cs)
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.1
	body.mesh = sm
	body.scale = Vector3(1, 1.15, 1)
	body.material_override = Gfx.pbr("gunmetal", 0.1, Color(0.35, 0.42, 0.3), 0.7, 0.8)
	add_child(body)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.016
	cm.bottom_radius = 0.02
	cm.height = 0.035
	cap.mesh = cm
	cap.position = Vector3(0, 0.06, 0)
	cap.material_override = Gfx.flat(Color(0.6, 0.6, 0.62), 1.0, 0.3)
	add_child(cap)


func _on_body_entered(_body: Node3D) -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and loop.root:
		var sfx_node := loop.root.get_node_or_null("Sfx")
		if sfx_node:
			sfx_node.call("play_at", "impact_metal", global_position, -7.0, 0.2, 12.0, 2.0)


func _physics_process(delta: float) -> void:
	fuse -= delta
	if fuse <= 0.0:
		Combat.explode(get_tree(), global_position, 7.5, 140.0, attacker)
		queue_free()
