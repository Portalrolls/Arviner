class_name FX
extends RefCounted
## Stateless visual effect spawners: muzzle flashes, impacts, decals, blood, casings, tracers, explosions.

static var _decals: Array = []
const MAX_DECALS := 90
static var _mat_cache := {}


static func _particle_mat(kind: String) -> StandardMaterial3D:
	if _mat_cache.has(kind):
		return _mat_cache[kind]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Gfx.tex("soft_particle")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.particles_anim_h_frames = 1
	m.particles_anim_v_frames = 1
	match kind:
		"fire":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		"spark":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_texture = null
		"smoke":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		"debris":
			m.albedo_texture = null
			m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_:
			pass
	_mat_cache[kind] = m
	return m


static func _scene() -> Node:
	return Engine.get_main_loop().current_scene


static func _audio() -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and loop.root:
		return loop.root.get_node_or_null("Sfx")
	return null


static func _cpu(parent: Node, pos: Vector3, amount: int, life: float, kind: String, mesh_size: float, color: Color,
		speed_min: float, speed_max: float, dir: Vector3, spread: float, gravity: Vector3, scale_min: float = 1.0,
		scale_max: float = 1.0, ramp: Gradient = null, damping: float = 0.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = true
	p.local_coords = false
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.gravity = gravity
	p.scale_amount_min = scale_min
	p.scale_amount_max = scale_max
	p.damping_min = damping
	p.damping_max = damping
	p.color = color
	if ramp:
		p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(mesh_size, mesh_size)
	p.mesh = q
	p.material_override = _particle_mat(kind)
	if kind == "debris":
		var b := BoxMesh.new()
		b.size = Vector3(mesh_size, mesh_size, mesh_size) * 0.5
		p.mesh = b
		p.material_override = Gfx.flat(color, 0.0, 0.9)
		p.color = Color.WHITE
	parent.add_child(p)
	p.global_position = pos
	var t := p.get_tree().create_timer(life + 0.3)
	t.timeout.connect(p.queue_free)
	return p


static func _ramp(c0: Color, c1: Color, mid: Color = Color.TRANSPARENT) -> Gradient:
	var g := Gradient.new()
	if mid.a > 0.0:
		g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		g.colors = PackedColorArray([c0, mid, c1])
	else:
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([c0, c1])
	return g


# ------------------------------------------------------------------ muzzle flash
static func build_flash_node(scale_mul: float) -> Node3D:
	var root := Node3D.new()
	root.name = "MuzzleFX"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = Gfx.tex("muzzle_flash")
	mat.albedo_color = Color(1.6, 1.3, 0.9, 1.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	for i in 3:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.28, 0.28) * scale_mul
		q.mesh = qm
		q.material_override = mat
		q.position = Vector3(0, 0, -0.05 * scale_mul * (i + 1) * 0.5)
		q.rotation_degrees = Vector3(0, 0, i * 60.0)
		q.name = "Q%d" % i
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(q)
	# side-on quad so the flash is visible from the player's own view and from the side
	var cone := MeshInstance3D.new()
	var qm2 := QuadMesh.new()
	qm2.size = Vector2(0.34, 0.12) * scale_mul
	cone.mesh = qm2
	cone.material_override = mat
	cone.rotation_degrees = Vector3(0, 90, 0)
	cone.position = Vector3(0, 0, -0.1 * scale_mul)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cone)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 6.0 * scale_mul
	light.omni_range = 7.0
	light.shadow_enabled = false
	light.light_specular = 1.5
	root.add_child(light)
	root.visible = false
	return root


static func fire_flash(flash: Node3D) -> void:
	if flash == null:
		return
	flash.visible = true
	flash.rotation.z = randf() * TAU
	var s := randf_range(0.8, 1.25)
	flash.scale = Vector3(s, s, s)
	var tw := flash.create_tween()
	tw.tween_interval(0.04)
	tw.tween_callback(func(): flash.visible = false)


static func muzzle_smoke(pos: Vector3, dir: Vector3, amount: float = 1.0) -> void:
	var sc := _scene()
	if sc == null:
		return
	var ramp := _ramp(Color(0.75, 0.75, 0.78, 0.22), Color(0.6, 0.6, 0.62, 0.0))
	_cpu(sc, pos, int(5 * amount), 1.1, "smoke", 0.14, Color.WHITE, 0.4, 1.4, dir, 14.0, Vector3(0, 0.25, 0), 1.0, 2.8, ramp, 1.5)
	var sp := _ramp(Color(1, 0.85, 0.5, 1), Color(1, 0.3, 0.05, 0))
	_cpu(sc, pos, int(7 * amount), 0.25, "spark", 0.012, Color.WHITE, 3.0, 9.0, dir, 24.0, Vector3(0, -9.0, 0), 1.0, 1.0, sp)


# ------------------------------------------------------------------ casings
static func eject_casing(pos: Vector3, basis: Basis, shell: bool = false) -> void:
	var sc := _scene()
	if sc == null:
		return
	var rb := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.005
	shape.height = 0.04 if shell else 0.02
	cs.shape = shape
	rb.add_child(cs)
	var m := CylinderMesh.new()
	m.top_radius = 0.0045 if not shell else 0.009
	m.bottom_radius = 0.0055 if not shell else 0.009
	m.height = 0.02 if not shell else 0.04
	m.radial_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Gfx.flat(Color(0.8, 0.58, 0.22) if not shell else Color(0.7, 0.08, 0.06), 1.0 if not shell else 0.0, 0.25)
	rb.add_child(mi)
	rb.mass = 0.01
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.continuous_cd = true
	sc.add_child(rb)
	rb.global_position = pos
	rb.global_transform.basis = basis
	rb.linear_velocity = basis * Vector3(randf_range(1.8, 3.0), randf_range(1.5, 2.5), randf_range(-0.6, 0.6))
	rb.angular_velocity = Vector3(randf_range(-30, 30), randf_range(-30, 30), randf_range(-30, 30))
	var snd_t := rb.get_tree().create_timer(0.35)
	snd_t.timeout.connect(func():
		if is_instance_valid(rb):
			var sfx_node := _audio()
			if sfx_node:
				sfx_node.call("play_at", "shell_drop", rb.global_position, -14.0, 0.2, 15.0, 2.0)
	)
	var t := rb.get_tree().create_timer(6.0)
	t.timeout.connect(rb.queue_free)


# ------------------------------------------------------------------ tracers
static func tracer(from: Vector3, to: Vector3, width: float = 0.012) -> void:
	var sc := _scene()
	if sc == null:
		return
	var dist := from.distance_to(to)
	if dist < 1.0:
		return
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	var len := minf(dist, 7.0)
	box.size = Vector3(width, width, len)
	m.mesh = box
	m.material_override = Gfx.flat(Color(1, 0.8, 0.45), 0, 0.5, Color(1.0, 0.7, 0.3), 5.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sc.add_child(m)
	var dir := (to - from).normalized()
	m.global_position = from + dir * (len * 0.5 + 0.5)
	m.look_at(to, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var travel := dir * (dist - len - 0.5)
	var tw := m.create_tween()
	tw.tween_property(m, "global_position", m.global_position + travel, minf(dist / 400.0, 0.25))
	tw.tween_callback(m.queue_free)


# ------------------------------------------------------------------ impacts
static func surface_of(collider: Object) -> String:
	if collider and collider is Node and (collider as Node).has_meta("surface"):
		return (collider as Node).get_meta("surface")
	return "concrete"


static func impact(pos: Vector3, normal: Vector3, collider: Object, sound: bool = true) -> void:
	var sc := _scene()
	if sc == null:
		return
	var surf := surface_of(collider)
	var dust_col := Color(0.62, 0.6, 0.57, 0.5)
	var debris_col := Color(0.45, 0.44, 0.42)
	var snd := "impact_concrete"
	var spark := false
	match surf:
		"metal":
			spark = true
			dust_col = Color(0.5, 0.5, 0.52, 0.18)
			debris_col = Color(0.3, 0.3, 0.32)
			snd = "impact_metal"
		"wood":
			dust_col = Color(0.55, 0.4, 0.25, 0.35)
			debris_col = Color(0.5, 0.33, 0.18)
			snd = "impact_wood"
		"dirt":
			dust_col = Color(0.4, 0.3, 0.2, 0.5)
			debris_col = Color(0.3, 0.22, 0.14)
		"glass":
			dust_col = Color(0.8, 0.9, 0.95, 0.2)
			debris_col = Color(0.8, 0.9, 0.95)
		"plastic":
			dust_col = Color(0.65, 0.8, 0.86, 0.24)
			debris_col = Color(0.2, 0.34, 0.4)
			snd = "impact_wood"
	var ramp := _ramp(dust_col, Color(dust_col.r, dust_col.g, dust_col.b, 0.0))
	_cpu(sc, pos + normal * 0.02, 6, 0.8, "smoke", 0.16, Color.WHITE, 0.3, 1.2, normal, 35.0, Vector3(0, 0.1, 0), 0.8, 2.2, ramp, 2.0)
	_cpu(sc, pos + normal * 0.02, 8, 0.6, "debris", 0.025, debris_col, 1.5, 5.0, normal, 45.0, Vector3(0, -9.8, 0), 0.5, 1.4)
	if spark:
		var sp := _ramp(Color(1, 0.9, 0.55, 1), Color(1, 0.35, 0.05, 0))
		_cpu(sc, pos + normal * 0.02, 14, 0.4, "spark", 0.014, Color.WHITE, 3.0, 8.0, normal, 50.0, Vector3(0, -9.8, 0), 1.0, 1.0, sp)
	if surf != "glass":
		_decal(pos, normal, "bullet_hole", Vector3(0.09, 0.2, 0.09), Color.WHITE, collider)
	if sound:
		var sfx_node := _audio()
		if sfx_node:
			sfx_node.call("play_at", snd, pos, -4.0, 0.12, 50.0, 5.0)


static func shatter_glass(panel_transform: Transform3D, hit_pos: Vector3, normal: Vector3, direction: Vector3, panel_size: Vector2) -> void:
	var sc := _scene()
	if sc == null:
		return
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.68, 0.84, 0.92, 0.46)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	glass_mat.roughness = 0.055
	glass_mat.metallic = 0.04
	glass_mat.metallic_specular = 0.95
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tangent := panel_transform.basis.x.normalized()
	var bitangent := panel_transform.basis.y.normalized()
	var outward := normal.normalized()
	for i in 28:
		var w := randf_range(0.07, 0.2)
		var h := randf_range(0.07, 0.19)
		var tip := Vector3(randf_range(-w * 0.32, w * 0.32), h * 0.5, 0.0)
		var a := Vector3(-w * 0.5, -h * 0.5, 0.0)
		var b := Vector3(w * 0.5, -h * 0.5, 0.0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(tip)
		st.add_vertex(tip)
		st.add_vertex(b)
		st.add_vertex(a)
		st.generate_normals()
		var shard_mesh := st.commit()
		var shard := RigidBody3D.new()
		shard.mass = 0.018
		shard.collision_layer = 0
		shard.collision_mask = 1
		shard.gravity_scale = 1.0
		shard.linear_damp = 0.18
		shard.angular_damp = 0.3
		var visual := MeshInstance3D.new()
		visual.mesh = shard_mesh
		visual.material_override = glass_mat
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.add_child(visual)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(w, h, 0.012)
		collision.shape = shape
		shard.add_child(collision)
		sc.add_child(shard)
		var offset_x := randf_range(-panel_size.x * 0.5, panel_size.x * 0.5)
		var offset_y := randf_range(-panel_size.y * 0.5, panel_size.y * 0.5)
		var spawn_pos := hit_pos + tangent * offset_x * 0.16 + bitangent * offset_y * 0.16 + outward * randf_range(0.0, 0.025)
		shard.global_transform = Transform3D(panel_transform.basis, spawn_pos)
		shard.linear_velocity = direction.normalized() * 2.0 + outward * randf_range(1.0, 4.0) + tangent * randf_range(-2.2, 2.2) + bitangent * randf_range(-2.0, 2.0)
		shard.angular_velocity = Vector3(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0), randf_range(-12.0, 12.0))
		var cleanup_piece := shard
		var timer := sc.get_tree().create_timer(randf_range(5.0, 7.0))
		timer.timeout.connect(func():
			if is_instance_valid(cleanup_piece):
				cleanup_piece.queue_free()
		)
	var glint := _ramp(Color(0.8, 0.95, 1.0, 0.9), Color(0.8, 0.95, 1.0, 0.0))
	_cpu(sc, hit_pos, 12, 0.35, "spark", 0.018, Color.WHITE, 1.5, 4.0, outward, 80.0, Vector3(0, -9.8, 0), 0.7, 1.3, glint, 0.6)
	var sfx_node := _audio()
	if sfx_node:
		sfx_node.call("play_at", "impact_metal", hit_pos, -3.0, 0.08, 45.0, 4.0)


static func _decal(pos: Vector3, normal: Vector3, tex_name: String, size: Vector3, tint: Color, collider: Object = null, life: float = 0.0) -> void:
	var sc := _scene()
	if sc == null:
		return
	var d := Decal.new()
	d.texture_albedo = Gfx.tex(tex_name)
	d.size = size
	d.modulate = tint
	d.cull_mask = 1
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.normal_fade = 0.2
	var parent: Node = sc
	if collider is Node3D and (collider as Node3D).has_meta("keep_decals"):
		parent = collider
	parent.add_child(d)
	d.global_position = pos
	var up := normal
	var ref := Vector3.FORWARD if absf(normal.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var x := ref.cross(up).normalized()
	var z := x.cross(up).normalized()
	d.global_transform.basis = Basis(x, up, z).rotated(up, randf() * TAU)
	_decals.append(d)
	if _decals.size() > MAX_DECALS:
		var old = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	if life > 0.0:
		var t := d.get_tree().create_timer(life)
		t.timeout.connect(func(): if is_instance_valid(d): d.queue_free())


static func blood_splat(pos: Vector3, normal: Vector3, amount: float = 1.0, dir: Vector3 = Vector3.ZERO) -> void:
	var sc := _scene()
	if sc == null:
		return
	var d := dir if dir != Vector3.ZERO else normal
	var ramp := _ramp(Color(0.5, 0.02, 0.02, 0.9), Color(0.25, 0.0, 0.0, 0.0))
	_cpu(sc, pos, int(10 * amount), 0.6, "smoke", 0.08, Color.WHITE, 1.0, 4.0, d, 30.0, Vector3(0, -6, 0), 0.6, 1.4, ramp, 1.5)
	_cpu(sc, pos, int(14 * amount), 0.7, "debris", 0.014, Color(0.45, 0.02, 0.02), 1.5, 6.0, d, 28.0, Vector3(0, -9.8, 0), 0.5, 1.2)
	# floor / wall spatter via short raycasts
	var space := sc.get_viewport().world_3d.direct_space_state if sc is Node3D else null
	if space == null:
		return
	var tries := int(3 * amount)
	for i in tries:
		var dirn := (d * 1.5 + Vector3(randf_range(-1, 1), randf_range(-1.2, 0.2), randf_range(-1, 1))).normalized()
		var q := PhysicsRayQueryParameters3D.create(pos, pos + dirn * 2.2, 1)
		var hit := space.intersect_ray(q)
		if hit:
			var s := randf_range(0.25, 0.6)
			_decal(hit.position, hit.normal, "blood_decal", Vector3(s, 0.3, s), Color(1, 1, 1, randf_range(0.7, 1.0)), null, 0.0)


static func blood_drip(pos: Vector3) -> void:
	var sc := _scene()
	if sc == null:
		return
	var space := (sc as Node3D).get_world_3d().direct_space_state if sc is Node3D else null
	if space == null:
		return
	var q := PhysicsRayQueryParameters3D.create(pos, pos + Vector3.DOWN * 3.0, 1)
	var hit := space.intersect_ray(q)
	if hit:
		var s := randf_range(0.08, 0.2)
		_decal(hit.position, hit.normal, "blood_decal", Vector3(s, 0.3, s), Color(0.8, 0.8, 0.8, 0.9))


# ------------------------------------------------------------------ explosion
static func explosion(pos: Vector3, radius: float = 7.0) -> void:
	var sc := _scene()
	if sc == null:
		return
	var sfx_node := _audio()
	if sfx_node:
		sfx_node.call("play_at", "explosion", pos, 4.0, 0.03, 200.0, 25.0)
	# flash light
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = 40.0
	l.omni_range = radius * 2.5
	sc.add_child(l)
	l.global_position = pos + Vector3.UP * 0.5
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)
	# fireball
	var fire := _ramp(Color(1.0, 0.85, 0.5, 1.0), Color(0.5, 0.08, 0.0, 0.0), Color(1.0, 0.45, 0.1, 0.85))
	_cpu(sc, pos + Vector3.UP * 0.3, 40, 0.9, "fire", 1.2, Color.WHITE, 1.5, 6.0, Vector3.UP, 180.0, Vector3(0, 1.2, 0), 0.8, 2.6, fire, 2.0)
	var smoke := _ramp(Color(0.12, 0.11, 0.1, 0.8), Color(0.2, 0.2, 0.2, 0.0), Color(0.15, 0.14, 0.13, 0.7))
	_cpu(sc, pos + Vector3.UP * 0.5, 28, 4.5, "smoke", 1.8, Color.WHITE, 0.8, 4.0, Vector3.UP, 70.0, Vector3(0, 0.9, 0), 1.0, 3.2, smoke, 1.2)
	var sp := _ramp(Color(1, 0.9, 0.55, 1), Color(1, 0.3, 0.05, 0))
	_cpu(sc, pos + Vector3.UP * 0.3, 70, 1.3, "spark", 0.03, Color.WHITE, 8.0, 24.0, Vector3.UP, 120.0, Vector3(0, -12, 0), 1.0, 1.0, sp)
	_cpu(sc, pos + Vector3.UP * 0.3, 40, 2.0, "debris", 0.09, Color(0.35, 0.33, 0.3), 5.0, 14.0, Vector3.UP, 100.0, Vector3(0, -14, 0), 0.4, 1.6)
	# shockwave sphere
	var sw := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sw.mesh = sm
	var mat := Gfx.shader_mat("res://shaders/shockwave.gdshader", {"progress": 0.0})
	sw.material_override = mat
	sw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sc.add_child(sw)
	sw.global_position = pos + Vector3.UP * 0.3
	sw.scale = Vector3.ONE * 0.3
	var tw2 := sw.create_tween().set_parallel(true)
	tw2.tween_property(sw, "scale", Vector3.ONE * radius * 1.3, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw2.tween_method(func(v): mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.45)
	tw2.chain().tween_callback(sw.queue_free)
	# scorch decal
	var space := (sc as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 2.0, 1)
	var hit := space.intersect_ray(q)
	if hit:
		_decal(hit.position, hit.normal, "bullet_hole", Vector3(3.0, 1.0, 3.0), Color(0.5, 0.5, 0.5, 0.9))
