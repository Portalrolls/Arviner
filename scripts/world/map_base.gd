class_name MapBase
extends Node3D

const BREAKABLE_GLASS = preload("res://scripts/world/breakable_glass.gd")
## Base for procedural maps: geometry helpers, props, lighting, environment, navigation.

var geo: NavigationRegion3D
var spawns := {"BLUE": [], "RED": []}     # Array[Transform3D]
var patrol: Array = []
var map_name := ""
var map_size := Vector2(40, 40)
var rng := RandomNumberGenerator.new()
var outdoors := false
var rain := false
var env: Environment
var sun: DirectionalLight3D
var anim_nodes: Array = []


func build() -> void:
	pass


func _init() -> void:
	rng.seed = 1337


func construct() -> void:
	geo = NavigationRegion3D.new()
	geo.name = "Geometry"
	add_child(geo)
	build()
	_bake_nav()


func _bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 40.0
	nm.region_min_size = 2.0
	geo.navigation_mesh = nm
	geo.bake_navigation_mesh(false)


# ------------------------------------------------------------------ geometry
func solid(pos: Vector3, size: Vector3, mat: Material, surface: String = "concrete", rot_deg: Vector3 = Vector3.ZERO, shadows: bool = true) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.set_meta("surface", surface)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = pos
	sb.rotation_degrees = rot_deg
	geo.add_child(sb)
	return sb


func solid_cyl(pos: Vector3, radius: float, height: float, mat: Material, surface: String = "metal", segs: int = 24) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.set_meta("surface", surface)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos
	geo.add_child(sb)
	return sb


func deco(parent: Node, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func ground(center: Vector3, size: Vector2, mat: Material, surface: String = "concrete", thick: float = 0.4) -> StaticBody3D:
	return solid(center + Vector3(0, -thick * 0.5, 0), Vector3(size.x, thick, size.y), mat, surface)


## Wall along x or z between a and b (xz), with door/window openings: [[t0, t1, bottom, top], ...] in metres along the wall.
func wall(a: Vector2, b: Vector2, height: float, thick: float, mat: Material, openings: Array = [], surface: String = "concrete", y0: float = 0.0) -> void:
	var dir := (b - a)
	var length := dir.length()
	var n := dir.normalized()
	var ang := -atan2(n.y, n.x)
	var segs: Array = []   # [t0, t1, y0, y1]
	var cuts := openings.duplicate()
	cuts.sort_custom(func(p, q): return p[0] < q[0])
	var cur := 0.0
	for o in cuts:
		if o[0] > cur:
			segs.append([cur, o[0], 0.0, height])
		if o[2] > 0.0:
			segs.append([o[0], o[1], 0.0, o[2]])
		if o[3] < height:
			segs.append([o[0], o[1], o[3], height])
		cur = o[1]
	if cur < length:
		segs.append([cur, length, 0.0, height])
	for s in segs:
		var l: float = s[1] - s[0]
		var h: float = s[3] - s[2]
		if l < 0.02 or h < 0.02:
			continue
		var mid: Vector2 = a + n * (s[0] + l * 0.5)
		var sb := solid(Vector3(mid.x, y0 + s[2] + h * 0.5, mid.y), Vector3(l, h, thick), mat, surface)
		sb.rotation.y = ang


func ramp(from: Vector3, to: Vector3, width: float, mat: Material, thick: float = 0.2) -> void:
	var d := to - from
	var l := d.length()
	var mid := (from + to) * 0.5
	var sb := solid(mid, Vector3(width, thick, l), mat, "concrete")
	sb.look_at_from_position(mid, to, Vector3.UP)
	sb.position -= sb.global_transform.basis.y * thick * 0.5


func stairs(from: Vector3, dir: Vector3, steps: int, rise: float, run: float, width: float, mat: Material) -> void:
	var d := dir.normalized()
	var side := d.cross(Vector3.UP)
	var ang := atan2(-d.x, -d.z)
	for i in steps:
		var p := from + d * (run * (i + 0.5)) + Vector3(0, rise * (i + 0.5), 0)
		var sb := solid(p, Vector3(width, rise, run), mat, "concrete")
		sb.rotation.y = ang
		sb.position.y -= 0.0


# ------------------------------------------------------------------ lights
func lamp(pos: Vector3, color: Color = Color(1.0, 0.9, 0.75), energy: float = 3.0, rng_m: float = 12.0, shadow: bool = false, flicker: bool = false, fixture: bool = true, spot_down: bool = false) -> Light3D:
	var l: Light3D
	if spot_down:
		var s := SpotLight3D.new()
		s.spot_angle = 70.0
		s.spot_range = rng_m
		s.rotation_degrees = Vector3(-90, 0, 0)
		l = s
	else:
		var o := OmniLight3D.new()
		o.omni_range = rng_m
		o.omni_attenuation = 1.3
		l = o
	l.light_color = color
	l.light_energy = energy
	l.shadow_enabled = shadow
	l.position = pos
	add_child(l)
	var emat := Gfx.flat(color, 0, 0.4, color, 4.0)
	if fixture:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.06, 0.18)
		m.mesh = bm
		m.material_override = emat
		m.position = pos + Vector3(0, 0.12, 0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	if flicker:
		var a := MicroAnim.new()
		a.mode = MicroAnim.Mode.FLICKER
		a.light = l
		a.base_energy = energy
		a.emissive = emat
		a.base_emit = 4.0
		a.speed = 1.0
		add_child(a)
	return l


func spin(node: Node3D, speed: float, axis: Vector3 = Vector3.UP) -> void:
	var a := MicroAnim.new()
	a.mode = MicroAnim.Mode.SPIN
	a.speed = speed
	a.axis = axis
	a.position = node.position
	node.get_parent().add_child(a)
	node.reparent(a, false)
	node.position = Vector3.ZERO


func sway(node: Node3D, speed: float = 1.0, amp: float = 1.0) -> void:
	var a := MicroAnim.new()
	a.mode = MicroAnim.Mode.SWAY
	a.speed = speed
	a.amp = amp
	node.add_child(a)
	a.reparent(node.get_parent(), true)
	node.reparent(a, true)
	a._base_rot = Vector3.ZERO


# ------------------------------------------------------------------ props
func crate(pos: Vector3, size: float = 1.0, rot_y: float = 0.0, kind: int = 0) -> void:
	if kind == 0 and ResourceLoader.exists("res://assets/models/polyhaven/old_military_crate/model.gltf"):
		var scale_factor := size / 0.8
		var real_crate := imported_prop(
			"old_military_crate",
			pos,
			Vector3(size, size * 0.4, size * 0.56),
			"wood",
			rot_y,
			Vector3.ONE * scale_factor,
			Vector3(0.5 * scale_factor, 0, 0),
			true
		)
		if real_crate:
			return
	var mat: Material = Gfx.pbr("wood", 0.9, Color(1, 0.95, 0.9)) if kind == 0 else Gfx.pbr("metal_plate", 1.0, Color(0.55, 0.62, 0.5), 0.5, 0.9)
	var sb := solid(pos + Vector3(0, size * 0.5, 0), Vector3(size, size, size), mat, "wood" if kind == 0 else "metal", Vector3(0, rot_y, 0))
	# frame battens on the procedural fallback only
	var bat := Gfx.pbr("wood", 0.5, Color(0.7, 0.6, 0.5))
	for side in [-1, 1]:
		for axis in [0, 1]:
			if kind == 0:
				var beam_size := Vector3(size * 1.02, 0.08, 0.08) if axis == 0 else Vector3(0.08, size * 1.02, 0.08)
				var beam_pos := Vector3(0, side * size * 0.46 if axis == 0 else 0, size * 0.5)
				if axis == 1:
					beam_pos = Vector3(side * size * 0.46, 0, size * 0.5)
				deco(sb, _bm(beam_size), bat, beam_pos)
				deco(sb, _bm(beam_size), bat, beam_pos * Vector3(1, 1, -1))


func _bm(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func barrel(pos: Vector3, color: Color = Color(0.2, 0.35, 0.55)) -> void:
	var model_path := "res://assets/models/polyhaven/Barrel_02/model.glb"
	if not ResourceLoader.exists(model_path):
		model_path = "res://assets/models/polyhaven/Barrel_02/model.gltf"
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed:
			var model_body := StaticBody3D.new()
			model_body.collision_layer = 1
			model_body.collision_mask = 0
			model_body.set_meta("surface", "plastic")
			model_body.position = pos
			var collision := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = 0.3
			shape.height = 0.9
			collision.shape = shape
			collision.position.y = 0.45
			model_body.add_child(collision)
			var model := packed.instantiate() as Node3D
			if model:
				model_body.add_child(model)
				geo.add_child(model_body)
				return
	var body := solid_cyl(pos + Vector3(0, 0.45, 0), 0.3, 0.9, Gfx.pbr("barrel", 0.5, color, 0.7, 0.9), "metal", 20)
	for y in [-0.28, 0.0, 0.28]:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.31
		cm.bottom_radius = 0.31
		cm.height = 0.04
		cm.radial_segments = 20
		deco(body, cm, Gfx.flat(color * 0.6, 0.8, 0.4), Vector3(0, y, 0))


func imported_prop(asset_id: String, pos: Vector3, collision_size: Vector3, surface: String = "metal", rot_y: float = 0.0, model_scale: Vector3 = Vector3.ONE, visual_offset: Vector3 = Vector3.ZERO, hide_variant_b: bool = false, include_prefix: String = "") -> StaticBody3D:
	var model_path := "res://assets/models/polyhaven/" + asset_id + "/model.gltf"
	if not ResourceLoader.exists(model_path):
		model_path = "res://assets/models/polyhaven/" + asset_id + "/model.glb"
	if not ResourceLoader.exists(model_path):
		return null
	var packed := load(model_path) as PackedScene
	if packed == null:
		return null
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", surface)
	body.position = pos
	body.rotation_degrees.y = rot_y
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = collision_size
	collision.shape = shape
	collision.position.y = collision_size.y * 0.5
	body.add_child(collision)
	var model := packed.instantiate() as Node3D
	if model == null:
		body.free()
		return null
	model.scale = model_scale
	model.position = visual_offset
	if hide_variant_b:
		for node in model.find_children("*", "MeshInstance3D", true, false):
			if node.name.to_lower().ends_with("_b"):
				(node as MeshInstance3D).visible = false
	if not include_prefix.is_empty():
		for node in model.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).visible = node.name.begins_with(include_prefix)
	body.add_child(model)
	geo.add_child(body)
	return body


func imported_visual(asset_id: String, pos: Vector3, model_scale: Vector3 = Vector3.ONE, rot_deg: Vector3 = Vector3.ZERO, visual_offset: Vector3 = Vector3.ZERO) -> Node3D:
	var model_path := "res://assets/models/polyhaven/" + asset_id + "/model.gltf"
	if not ResourceLoader.exists(model_path):
		model_path = "res://assets/models/polyhaven/" + asset_id + "/model.glb"
	if not ResourceLoader.exists(model_path):
		return null
	var packed := load(model_path) as PackedScene
	if packed == null:
		return null
	var model := packed.instantiate() as Node3D
	if model == null:
		return null
	model.scale = model_scale
	model.rotation_degrees = rot_deg
	model.position = pos + visual_offset
	geo.add_child(model)
	return model


func generator_prop(pos: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	var body := imported_prop("portable_generator", pos, Vector3(0.84, 0.6, 0.58), "metal", rot_y)
	if body == null:
		return null
	var model := body.get_child(1) as Node3D
	var dial := model.find_child("portable_generator_dial", true, false) as Node3D
	if dial:
		var base_angle := dial.rotation.x
		var dial_tween := dial.create_tween().set_loops()
		dial_tween.tween_property(dial, "rotation:x", base_angle + 0.06, 1.3).set_trans(Tween.TRANS_SINE)
		dial_tween.tween_property(dial, "rotation:x", base_angle - 0.06, 1.3).set_trans(Tween.TRANS_SINE)
	var indicator := OmniLight3D.new()
	indicator.position = Vector3(-0.260, 0.438, 0.238)
	indicator.light_color = Color(0.9, 0.48, 0.16)
	indicator.light_energy = 0.2
	indicator.omni_range = 1.2
	body.add_child(indicator)
	var blink := body.create_tween().set_loops()
	blink.tween_property(indicator, "light_energy", 0.8, 0.7)
	blink.tween_property(indicator, "light_energy", 0.2, 0.7)
	return body


func flood_light(pos: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	var body := imported_prop("flood_lights", pos, Vector3(0.85, 1.9, 0.75), "metal", rot_y, Vector3.ONE, Vector3(-1.0, 0, 0), false, "flood_lights_standing_single_")
	if body == null:
		return null
	var model := body.get_child(1) as Node3D
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 1.58, 0.05)
	spot.rotation_degrees.x = -55
	spot.spot_range = 12.0
	spot.spot_angle = 42.0
	spot.light_energy = 2.2
	model.add_child(spot)
	return body


func security_camera(pos: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	var body := imported_prop("security_camera_01", pos, Vector3(0.18, 0.3, 0.56), "metal", rot_y)
	if body == null:
		return null
	var model := body.get_child(1) as Node3D
	var sweep := model.create_tween().set_loops()
	sweep.tween_property(model, "rotation:y", 0.12, 2.4).set_trans(Tween.TRANS_SINE)
	sweep.tween_property(model, "rotation:y", -0.12, 4.8).set_trans(Tween.TRANS_SINE)
	sweep.tween_property(model, "rotation:y", 0.0, 2.4).set_trans(Tween.TRANS_SINE)
	var led := OmniLight3D.new()
	led.position = Vector3(0, 0.04, 0.24)
	led.light_color = Color(0.85, 0.08, 0.05)
	led.light_energy = 0.15
	led.omni_range = 1.2
	model.add_child(led)
	var blink := model.create_tween().set_loops()
	blink.tween_property(led, "light_energy", 0.65, 0.55)
	blink.tween_property(led, "light_energy", 0.15, 0.55)
	return body


func glass_panel(pos: Vector3, size: Vector2, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var panel = BREAKABLE_GLASS.new()
	panel.setup(size)
	panel.position = pos
	panel.rotation_degrees = rot_deg
	geo.add_child(panel)
	return panel


func container(pos: Vector3, rot_y: float = 0.0, color: Color = Color(0.7, 0.25, 0.15), stack: int = 1) -> void:
	for i in stack:
		var sb := solid(pos + Vector3(0, 1.3 + i * 2.6, 0), Vector3(2.45, 2.6, 6.1), Gfx.pbr("corrugated", 1.0, color, 0.5, 0.8), "metal", Vector3(0, rot_y, 0))
		# door end frame
		var fr := Gfx.pbr("metal_plate", 0.6, color * 0.6, 0.6, 0.8)
		for z in [-3.07, 3.07]:
			deco(sb, _bm(Vector3(2.5, 2.65, 0.1)), fr, Vector3(0, 0, z))
		for x in [-1.24, 1.24]:
			deco(sb, _bm(Vector3(0.08, 2.65, 6.2)), fr, Vector3(x, 0, 0))


func jersey(pos: Vector3, rot_y: float = 0.0) -> void:
	solid(pos + Vector3(0, 0.4, 0), Vector3(0.5, 0.8, 2.4), Gfx.pbr("concrete", 1.0, Color(0.95, 0.95, 0.95)), "concrete", Vector3(0, rot_y, 0))


func sandbags(pos: Vector3, rot_y: float = 0.0, w: float = 2.0) -> void:
	var m := Gfx.pbr("fabric_camo", 0.4, Color(0.9, 0.85, 0.7))
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.set_meta("surface", "dirt")
	root.position = pos
	root.rotation_degrees.y = rot_y
	geo.add_child(root)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, 0.9, 0.7)
	cs.shape = bs
	cs.position.y = 0.45
	root.add_child(cs)
	for row in 3:
		var n := int(w / 0.5) - (row % 2)
		for i in n:
			var s := SphereMesh.new()
			s.radius = 0.25
			s.height = 0.5
			s.radial_segments = 12
			s.rings = 6
			var mi := deco(root, s, m, Vector3(-w * 0.5 + 0.25 + i * 0.5 + (row % 2) * 0.25, 0.14 + row * 0.27, 0.0))
			mi.scale = Vector3(1.0, 0.55, 0.78)


func car(pos: Vector3, rot_y: float = 0.0, color: Color = Color(0.55, 0.1, 0.1)) -> void:
	var paint := Gfx.pbr("metal_plate", 2.0, color, 0.85, 0.35, 0.3, false, 1.0)
	var glass := Gfx.flat(Color(0.08, 0.1, 0.12, 0.8), 0.2, 0.05)
	var tire := Gfx.pbr("rubber", 0.3)
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.set_meta("surface", "metal")
	root.position = pos
	root.rotation_degrees.y = rot_y
	geo.add_child(root)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.9, 1.3, 4.5)
	cs.shape = bs
	cs.position.y = 0.75
	root.add_child(cs)
	deco(root, Gfx.rbox(Vector3(1.9, 0.6, 4.5), 0.18, 4), paint, Vector3(0, 0.6, 0))
	deco(root, Gfx.rbox(Vector3(1.65, 0.55, 2.3), 0.2, 4), glass, Vector3(0, 1.12, 0.1))
	deco(root, Gfx.rbox(Vector3(1.6, 0.06, 2.1), 0.02, 2), paint, Vector3(0, 1.42, 0.1))
	for x in [-0.95, 0.95]:
		for z in [-1.4, 1.4]:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.34
			cm.bottom_radius = 0.34
			cm.height = 0.24
			cm.radial_segments = 18
			deco(root, cm, tire, Vector3(x, 0.34, z), Vector3(0, 0, 90))
	for x in [-0.65, 0.65]:
		deco(root, _bm(Vector3(0.35, 0.12, 0.05)), Gfx.flat(Color(1, 0.95, 0.8), 0, 0.2, Color(1, 0.95, 0.8), 1.5), Vector3(x, 0.72, -2.26))
		deco(root, _bm(Vector3(0.35, 0.1, 0.05)), Gfx.flat(Color(0.7, 0.05, 0.05), 0, 0.3, Color(0.8, 0.05, 0.03), 1.0), Vector3(x, 0.74, 2.26))


func dumpster(pos: Vector3, rot_y: float = 0.0) -> void:
	var sb := solid(pos + Vector3(0, 0.7, 0), Vector3(1.9, 1.4, 1.0), Gfx.pbr("metal_plate", 1.0, Color(0.2, 0.4, 0.28), 0.7, 0.7), "metal", Vector3(0, rot_y, 0))
	deco(sb, _bm(Vector3(2.0, 0.08, 1.1)), Gfx.flat(Color(0.1, 0.12, 0.12), 0.6, 0.5), Vector3(0, 0.72, 0))


func shelf(pos: Vector3, length: float = 3.0, rot_y: float = 0.0, tiers: int = 4, loaded: bool = true) -> void:
	var metal := Gfx.pbr("metal_plate", 0.8, Color(0.25, 0.4, 0.6), 0.8, 0.6)
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.set_meta("surface", "metal")
	root.position = pos
	root.rotation_degrees.y = rot_y
	geo.add_child(root)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length, tiers * 0.7, 0.9)
	cs.shape = bs
	cs.position.y = tiers * 0.35
	root.add_child(cs)
	for x in [-length * 0.5 + 0.04, length * 0.5 - 0.04]:
		for z in [-0.42, 0.42]:
			deco(root, _bm(Vector3(0.07, tiers * 0.7 + 0.1, 0.07)), metal, Vector3(x, tiers * 0.35, z))
	for t in tiers + 1:
		deco(root, _bm(Vector3(length, 0.05, 0.9)), Gfx.pbr("diamond_plate", 0.8, Color(0.8, 0.8, 0.8), 0.7, 0.8), Vector3(0, 0.12 + t * 0.7 - (0.0), 0))
	if loaded:
		for t in tiers:
			var x := -length * 0.5 + 0.35
			while x < length * 0.5 - 0.3:
				var w := rng.randf_range(0.4, 0.8)
				var h := rng.randf_range(0.3, 0.55)
				if x + w > length * 0.5 - 0.1:
					break
				if rng.randf() < 0.82:
					var kind := rng.randi() % 3
					var mt: Material = Gfx.pbr("cardboard", 0.5, Color(1, 0.95, 0.9)) if kind < 2 else Gfx.pbr("barrel", 0.5, Color(0.6, 0.6, 0.65))
					deco(root, Gfx.rbox(Vector3(w, h, 0.62), 0.02, 2), mt, Vector3(x + w * 0.5, 0.15 + t * 0.7 + h * 0.5, rng.randf_range(-0.04, 0.04)), Vector3(0, rng.randf_range(-6, 6), 0))
				x += w + 0.06


func pallet(pos: Vector3, rot_y: float = 0.0, stack_h: int = 2) -> void:
	var sb := solid(pos + Vector3(0, 0.07 + stack_h * 0.25, 0), Vector3(1.2, 0.14 + stack_h * 0.5, 1.0), Gfx.pbr("cardboard", 0.6, Color(1, 0.95, 0.9)), "wood", Vector3(0, rot_y, 0))
	deco(sb, _bm(Vector3(1.22, 0.14, 1.02)), Gfx.pbr("wood", 0.5, Color(0.8, 0.7, 0.6)), Vector3(0, -(0.14 + stack_h * 0.5) * 0.5 + 0.07, 0))
	deco(sb, Gfx.rbox(Vector3(1.22, 0.02, 1.02), 0.01, 1), Gfx.flat(Color(0.8, 0.85, 0.9, 0.35), 0.0, 0.1), Vector3(0, 0, 0))


func fan(pos: Vector3, radius: float = 0.8, speed: float = 3.0) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var casing := TorusMesh.new()
	casing.inner_radius = radius * 0.95
	casing.outer_radius = radius * 1.08
	casing.rings = 20
	casing.ring_segments = 8
	deco(root, casing, Gfx.pbr("metal_plate", 1.0, Color(0.5, 0.5, 0.52), 0.8, 0.6), Vector3.ZERO, Vector3(90, 0, 0))
	var rotor := Node3D.new()
	root.add_child(rotor)
	for i in 5:
		var bl := deco(rotor, Gfx.rbox(Vector3(radius * 0.95, 0.02, radius * 0.22), 0.008, 1), Gfx.pbr("metal_plate", 1.0, Color(0.35, 0.35, 0.38), 0.8, 0.6), Vector3(radius * 0.5, 0, 0))
		bl.rotation_degrees.x = 20
		var holder := Node3D.new()
		rotor.add_child(holder)
		bl.reparent(holder, false)
		holder.rotation_degrees.y = i * 72.0
	var hub := SphereMesh.new()
	hub.radius = radius * 0.12
	hub.height = radius * 0.24
	deco(rotor, hub, Gfx.flat(Color(0.2, 0.2, 0.22), 0.8, 0.4), Vector3.ZERO)
	rotor.rotation_degrees.x = 0
	var a := MicroAnim.new()
	a.mode = MicroAnim.Mode.SPIN
	a.speed = speed
	a.axis = Vector3.UP
	root.add_child(a)
	rotor.reparent(a, false)


func pipe_run(a: Vector3, b: Vector3, radius: float = 0.1, color: Color = Color(0.5, 0.52, 0.55)) -> void:
	var d := b - a
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = d.length()
	cm.radial_segments = 12
	m.mesh = cm
	m.material_override = Gfx.pbr("metal_plate", 0.6, color, 0.85, 0.6)
	add_child(m)
	m.position = (a + b) * 0.5
	m.look_at_from_position(m.position, b, Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT)
	m.rotate_object_local(Vector3.RIGHT, PI * 0.5)


func steam_vent(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 2.4
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, 0.15, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.0
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	p.mesh = q
	var m := FX._particle_mat("smoke").duplicate() as StandardMaterial3D
	p.material_override = m
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	p.color_ramp = g
	p.position = pos
	add_child(p)


func dust_motes(center: Vector3, extents: Vector3, amount: int = 180) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 14.0
	p.preprocess = 10.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(0.2, 0.1, 0.1)
	p.spread = 180.0
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.12
	p.gravity = Vector3(0, -0.01, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.014)
	p.mesh = q
	var m := FX._particle_mat("fire").duplicate() as StandardMaterial3D
	m.albedo_color = Color(1, 0.95, 0.85, 0.45)
	p.material_override = m
	p.position = center
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


func make_rain(center: Vector3, extents: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 3500
	p.lifetime = 1.1
	p.preprocess = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(extents.x, 0.1, extents.z)
	p.direction = Vector3(0.12, -1, 0.05)
	p.spread = 1.0
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 28.0
	p.gravity = Vector3(0, -10, 0)
	p.local_coords = false
	var bm := BoxMesh.new()
	bm.size = Vector3(0.008, 0.55, 0.008)
	p.mesh = bm
	p.material_override = Gfx.flat(Color(0.75, 0.82, 0.9, 0.35), 0.0, 0.1, Color(0.75, 0.82, 0.9), 0.4)
	(p.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = center
	p.visibility_aabb = AABB(Vector3(-extents.x, -extents.y * 2, -extents.z), Vector3(extents.x * 2, extents.y * 2.2, extents.z * 2))
	add_child(p)
	Gfx.set_layers_recursive(p, 1)


func puddle(pos: Vector3, size: Vector2, rot_y: float = 0.0, rain_amt: float = 0.0) -> void:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	m.mesh = pm
	m.material_override = Gfx.shader_mat("res://shaders/water_puddle.gdshader", {"rain": rain_amt})
	m.position = pos + Vector3(0, 0.012, 0)
	m.rotation_degrees.y = rot_y
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func hanging_cable(a: Vector3, b: Vector3, sag: float = 0.6) -> void:
	var prev := a
	var n := 8
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0)
		var d := p - prev
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.02
		cm.height = d.length()
		cm.radial_segments = 6
		m.mesh = cm
		m.material_override = Gfx.flat(Color(0.03, 0.03, 0.03), 0.2, 0.6)
		add_child(m)
		m.position = (prev + p) * 0.5
		m.look_at_from_position(m.position, p, Vector3.UP)
		m.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		prev = p


func banner(pos: Vector3, size: Vector2, color: Color, rot_y: float = 0.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y
	add_child(root)
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	var mat := Gfx.pbr("fabric_dark", 0.6, color)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.position = Vector3(0, -size.y * 0.5, 0)
	root.add_child(m)
	var a := MicroAnim.new()
	a.mode = MicroAnim.Mode.SWAY
	a.speed = 1.3
	a.amp = 1.0
	root.add_child(a)
	m.reparent(a, false)


func add_sky_env(top: Color, horizon: Color, ground_c: Color, sun_energy: float, sun_dir: Vector3, sun_color: Color, ambient: float = 1.0, fog_density: float = 0.0, fog_color: Color = Color(0.6, 0.65, 0.7), exposure: float = 1.0) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = top
	psm.sky_horizon_color = horizon
	psm.ground_horizon_color = horizon.darkened(0.2)
	psm.ground_bottom_color = ground_c
	psm.sun_angle_max = 25.0
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = exposure
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssil_enabled = false
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.05
	if fog_density > 0.0:
		env.fog_enabled = true
		env.fog_light_color = fog_color
		env.fog_density = fog_density
		env.fog_sun_scatter = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if sun_energy > 0.0:
		sun = DirectionalLight3D.new()
		sun.rotation_degrees = sun_dir
		sun.light_energy = sun_energy
		sun.light_color = sun_color
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 70.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.shadow_blur = 1.2
		sun.light_angular_distance = 0.5
		add_child(sun)
	# Soft shadowless fill so faces turned away from lights never go pitch black.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-40, 150, 0)
	fill.light_energy = 0.28
	fill.light_color = Color(0.85, 0.9, 1.0)
	fill.shadow_enabled = false
	add_child(fill)
	# Capture indoor and outdoor geometry once so metal viewmodels have a stable environment to reflect.
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		_add_probe()


func _add_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(map_size.x, 14, map_size.y)
	probe.position = Vector3(0, 5, 0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.interior = not outdoors
	probe.box_projection = true
	probe.intensity = 1.0
	add_child(probe)


func spawn_points(team: String, center: Vector3, spread: Vector2, count: int, facing_y: float) -> void:
	for i in count:
		var p := center + Vector3(-spread.x * 0.5 + spread.x * (float(i) + 0.5) / count, 0.1, rng.randf_range(-spread.y, spread.y) * 0.5)
		var t := Transform3D(Basis(Vector3.UP, facing_y), p)
		spawns[team].append(t)
