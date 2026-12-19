class_name WeaponModels
extends RefCounted
## Procedural, hand-modelled weapon meshes. Weapon space: -Z = muzzle, +Y = up, origin near the grip/receiver.
## Every model exposes Markers: Muzzle, Eject, RightGrip, LeftGrip, Sight and animated parts (Mag, Bolt, Slide, Pump).

static func metal(tint: Color = Color.WHITE, rough_mul: float = 1.0) -> StandardMaterial3D:
	return Gfx.pbr("gunmetal", 0.18, tint * 1.8, 1.0, rough_mul, 0.7, false, 0.4)


static func anodized(tint: Color = Color(0.16, 0.17, 0.18)) -> StandardMaterial3D:
	return Gfx.pbr("gunmetal", 0.2, tint * 5.0, 0.9, 0.75, 0.6, false, 0.55)


static func poly(tint: Color = Color.WHITE) -> StandardMaterial3D:
	return Gfx.pbr("polymer", 0.12, tint * 2.4, 0.0, 1.0, 1.0, false, 0.3)


static func grip_mat(tint: Color = Color.WHITE) -> StandardMaterial3D:
	return Gfx.pbr("grip", 0.06, tint, 0.0, 1.0, 1.3, false, 0.0)


static func rubber() -> StandardMaterial3D:
	return Gfx.pbr("rubber", 0.1, Color.WHITE, 0.0, 1.0, 1.0)


static func brass() -> StandardMaterial3D:
	return Gfx.flat(Color(0.78, 0.55, 0.2), 1.0, 0.22)


static func dark() -> StandardMaterial3D:
	return Gfx.flat(Color(0.012, 0.012, 0.014), 0.2, 0.7)


static func glass_mat(tint: Color) -> ShaderMaterial:
	return Gfx.shader_mat("res://shaders/optic_glass.gdshader", {"tint": tint})


## Wrist-space bases for the right/left hand on each grip type (see HandRig for the local frame).
static func basis_pistol_grip() -> Basis:
	return Basis(Vector3.UP, deg_to_rad(-35.0)) * Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))


static func basis_support_under() -> Basis:
	return Basis.from_euler(Vector3(0, 0, PI))


static func basis_support_side() -> Basis:
	return Basis.from_euler(Vector3(0, 0, PI * 0.5))


static func basis_hammer() -> Basis:
	return Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))


static func _grip_marker(parent: Node3D, pos: Vector3, mname: String, b: Basis) -> Marker3D:
	var m := Gfx.marker(parent, pos, mname)
	m.basis = b
	return m


static func build(id: String, variant: String = "") -> Node3D:
	var root := Node3D.new()
	root.name = id
	match id:
		"carbine": _carbine(root)
		"pistol": _pistol(root)
		"shotgun": _shotgun(root)
		"knife": _knife(root)
		_: pass
	if variant != "":
		_variant(root, variant)
	return root


## Shop variants reuse the base grips (so hands stay correct) and add or recolour parts.
static func _variant(r: Node3D, v: String) -> void:
	var mz := r.get_node_or_null("Muzzle") as Node3D
	var sight := r.get_node_or_null("Sight") as Node3D
	var steel := metal(Color(0.5, 0.5, 0.52))
	match v:
		"smg":
			if mz:
				var z0 := mz.position.z
				Gfx.cyl_z(r, mz.position.x, mz.position.y, z0 + 0.01, z0 - 0.17, 0.021, 0.021, dark(), 20, "Suppressor")
				for i in 5:
					Gfx.box(r, Vector3(mz.position.x, mz.position.y, z0 - 0.025 - i * 0.03), Vector3(0.05, 0.003, 0.004), metal(), 0.001, Vector3(0, 0, 0 if i % 2 == 0 else 90))
				mz.position.z = z0 - 0.17
		"dmr":
			if mz:
				var z0 := mz.position.z
				Gfx.cyl_z(r, mz.position.x, mz.position.y, z0 + 0.02, z0 - 0.12, 0.013, 0.013, steel, 18, "BarrelExt")
				Gfx.cyl_z(r, mz.position.x, mz.position.y, z0 - 0.1, z0 - 0.15, 0.019, 0.019, dark(), 18, "Brake")
				mz.position.z = z0 - 0.15
			if sight:
				var sp := sight.position
				Gfx.cyl_z(r, sp.x, sp.y + 0.03, sp.z + 0.1, sp.z - 0.1, 0.021, 0.021, anodized(), 24, "ScopeTube")
				Gfx.cyl_z(r, sp.x, sp.y + 0.03, sp.z - 0.1, sp.z - 0.145, 0.03, 0.021, anodized(), 24, "ScopeBell")
				Gfx.cyl_z(r, sp.x, sp.y + 0.03, sp.z + 0.1, sp.z + 0.135, 0.021, 0.028, anodized(), 24, "ScopeEye")
				Gfx.cyl_z(r, sp.x, sp.y + 0.03, sp.z - 0.1455, sp.z - 0.1465, 0.027, 0.027, glass_mat(Color(0.3, 0.55, 1.0, 0.9)), 24, "ScopeGlass")
				Gfx.box(r, sp + Vector3(0, 0.008, 0.03), Vector3(0.018, 0.016, 0.03), anodized(), 0.002)
				Gfx.box(r, sp + Vector3(0, 0.008, -0.05), Vector3(0.018, 0.016, 0.03), anodized(), 0.002)
		"battle":
			if mz:
				var zb := mz.position.z
				Gfx.cyl_z(r, mz.position.x, mz.position.y, zb + 0.02, zb - 0.1, 0.012, 0.012, steel, 18, "BarrelExt")
				Gfx.cyl_z(r, mz.position.x, mz.position.y, zb - 0.09, zb - 0.14, 0.017, 0.017, dark(), 18, "Brake")
				mz.position.z = zb - 0.14
			var bm := r.get_node_or_null("Mag") as Node3D
			if bm:
				bm.scale = Vector3(1.0, 0.8, 1.0)
		"lmg":
			var lm := r.get_node_or_null("Mag") as Node3D
			if lm:
				Gfx.box(lm, Vector3(0, -0.11, 0), Vector3(0.06, 0.1, 0.12), anodized(), 0.006)
				Gfx.box(lm, Vector3(0, -0.17, 0), Vector3(0.064, 0.012, 0.126), steel, 0.003)
			if mz:
				var zl := mz.position.z
				Gfx.cyl_z(r, mz.position.x, mz.position.y, zl + 0.0, zl - 0.12, 0.016, 0.016, dark(), 18, "Shroud")
				mz.position.z = zl - 0.12
			Gfx.box(r, Vector3(0, -0.005, -0.5), Vector3(0.006, 0.12, 0.006), steel, 0.001, Vector3(0, 0, 0))
			Gfx.box(r, Vector3(0.04, -0.06, -0.5), Vector3(0.006, 0.006, 0.09), steel, 0.001, Vector3(0, 0, 25))
		"mpistol":
			var pm := r.get_node_or_null("Mag") as Node3D
			if pm:
				pm.scale = Vector3(1.0, 1.7, 1.0)
			if mz:
				var zp := mz.position.z
				Gfx.box(r, Vector3(mz.position.x, mz.position.y + 0.012, zp - 0.015), Vector3(0.024, 0.008, 0.07), steel, 0.002)
		"auto12":
			if mz:
				var za := mz.position.z
				Gfx.cyl_z(r, mz.position.x, mz.position.y - 0.025, za + 0.0, za - 0.2, 0.014, 0.014, steel, 18, "TubeMag")
				Gfx.box(r, Vector3(mz.position.x, mz.position.y + 0.02, za - 0.02), Vector3(0.012, 0.012, 0.05), dark(), 0.002)
		"slug":
			if mz:
				var zs := mz.position.z
				Gfx.cyl_z(r, mz.position.x, mz.position.y, zs + 0.0, zs - 0.12, 0.016, 0.016, steel, 18, "RifledBarrel")
				Gfx.cyl_z(r, mz.position.x, mz.position.y + 0.032, zs + 0.15, zs - 0.0, 0.01, 0.01, anodized(), 18, "SlugScope")
				mz.position.z = zs - 0.12
		"magnum":
			if mz:
				var z0 := mz.position.z
				Gfx.cyl_z(r, mz.position.x, mz.position.y - 0.004, z0 + 0.03, z0 - 0.07, 0.013, 0.013, steel, 18, "MagnumBarrel")
				Gfx.box(r, Vector3(mz.position.x, mz.position.y - 0.018, z0 - 0.02), Vector3(0.02, 0.012, 0.09), steel, 0.003)
				mz.position.z = z0 - 0.07
		"machete":
			Gfx.box(r, Vector3(0, 0.004, -0.31), Vector3(0.0058, 0.034, 0.2), Gfx.pbr("gunmetal", 0.25, Color(2.2, 2.2, 2.3), 0.9, 0.5, 0.3), 0.0012)
			Gfx.box(r, Vector3(0, 0.026, -0.31), Vector3(0.007, 0.004, 0.2), Gfx.flat(Color(0.08, 0.08, 0.09), 0.5, 0.3), 0.001)
			var t := r.get_node_or_null("Tip") as Node3D
			if t:
				t.position.z = -0.41
		"tanto":
			var dm := Gfx.flat(Color(0.05, 0.05, 0.06), 0.9, 0.35)
			Gfx.box(r, Vector3(0, 0.004, -0.11), Vector3(0.0066, 0.036, 0.19), dm, 0.001)
			var t2 := r.get_node_or_null("Tip") as Node3D
			if t2:
				t2.position.z = -0.21
		"karambit":
			var cm := Gfx.pbr("gunmetal", 0.25, Color(2.4, 2.4, 2.5), 0.9, 0.45, 0.3)
			for i in 6:
				var a := deg_to_rad(15.0 + i * 24.0)
				Gfx.box(r, Vector3(0, 0.02 + sin(a) * 0.06 - 0.03, -0.12 - cos(a) * 0.05), Vector3(0.006, 0.022, 0.05), cm, 0.001, Vector3(rad_to_deg(a) * 0.9, 0, 0))
			var ring := Gfx.cyl_y(r, Vector3(0.0, 0.0, 0.145), 0.026, 0.026, 0.006, Gfx.flat(Color(0.7, 0.1, 0.1), 0.3, 0.5))
			ring.rotation_degrees = Vector3(90, 0, 0)


# ------------------------------------------------------------------ CARBINE
static func _carbine(r: Node3D) -> void:
	var m := metal()
	var an := anodized()
	var pl := poly()
	var gr := grip_mat()
	var dk := dark()
	# receivers
	Gfx.box(r, Vector3(0, -0.018, 0.0), Vector3(0.033, 0.062, 0.17), an, 0.004)
	Gfx.box(r, Vector3(0, 0.03, -0.04), Vector3(0.035, 0.04, 0.3), an, 0.0035)
	Gfx.box(r, Vector3(0, 0.0, -0.003), Vector3(0.036, 0.004, 0.17), dark(), 0.001)
	# top rail with slots
	Gfx.box(r, Vector3(0, 0.0545, -0.09), Vector3(0.022, 0.006, 0.37), m, 0.0015)
	for i in 22:
		Gfx.box(r, Vector3(0, 0.0585, 0.07 - i * 0.0185), Vector3(0.0225, 0.0025, 0.0065), dk, 0.0005)
	# handguard w/ M-LOK slots
	Gfx.box(r, Vector3(0, 0.022, -0.3), Vector3(0.05, 0.05, 0.25), pl, 0.007)
	for side in [-1.0, 1.0]:
		for i in 5:
			Gfx.box(r, Vector3(side * 0.0252, 0.022, -0.215 - i * 0.045), Vector3(0.002, 0.012, 0.028), dk, 0.0006)
	for i in 4:
		Gfx.box(r, Vector3(0, -0.0035, -0.225 - i * 0.045), Vector3(0.012, 0.002, 0.028), dk, 0.0006)
	Gfx.box(r, Vector3(0, 0.0225, -0.42), Vector3(0.03, 0.03, 0.02), an, 0.003) # gas block / cap
	# barrel + muzzle device
	Gfx.cyl_z(r, 0, 0.022, -0.42, -0.56, 0.0072, 0.0072, m, 20)
	var fh := Gfx.cyl_z(r, 0, 0.022, -0.56, -0.615, 0.0105, 0.0105, m, 20, "FlashHider")
	for i in 3:
		Gfx.box(r, Vector3(0, 0.022, -0.575 - i * 0.012), Vector3(0.026, 0.0022, 0.005), dk, 0.0005)
		Gfx.box(r, Vector3(0, 0.022, -0.575 - i * 0.012), Vector3(0.0022, 0.026, 0.005), dk, 0.0005)
	Gfx.cyl_z(r, 0, 0.022, -0.6149, -0.6155, 0.0058, 0.0058, dk, 16)
	# front sight
	Gfx.box(r, Vector3(0, 0.054, -0.4), Vector3(0.012, 0.02, 0.014), m, 0.0015)
	Gfx.box(r, Vector3(0, 0.067, -0.4), Vector3(0.002, 0.012, 0.002), m, 0.0005)
	# magwell + magazine
	Gfx.box(r, Vector3(0, -0.052, -0.012), Vector3(0.032, 0.03, 0.074), an, 0.003)
	var mag := Node3D.new()
	mag.name = "Mag"
	mag.position = Vector3(0, -0.062, -0.012)
	mag.rotation_degrees = Vector3(-6, 0, 0)
	r.add_child(mag)
	Gfx.box(mag, Vector3(0, -0.065, 0), Vector3(0.0255, 0.14, 0.05), pl, 0.004)
	Gfx.box(mag, Vector3(0, -0.138, 0.0), Vector3(0.028, 0.012, 0.054), m, 0.003)
	for i in 5:
		Gfx.box(mag, Vector3(0, -0.02 - i * 0.025, -0.0255), Vector3(0.016, 0.003, 0.002), dk, 0.0005)
	Gfx.box(mag, Vector3(0, 0.006, 0), Vector3(0.02, 0.012, 0.042), brass(), 0.002)
	# pistol grip
	var pg := Node3D.new()
	pg.position = Vector3(0, -0.05, 0.075)
	pg.rotation_degrees = Vector3(-18, 0, 0)
	r.add_child(pg)
	Gfx.box(pg, Vector3(0, -0.04, 0), Vector3(0.031, 0.095, 0.04), gr, 0.008)
	Gfx.box(pg, Vector3(0, -0.092, 0.002), Vector3(0.033, 0.01, 0.043), pl, 0.004)
	# trigger guard + trigger + selector
	Gfx.box(r, Vector3(0, -0.062, 0.028), Vector3(0.006, 0.004, 0.065), m, 0.0015)
	Gfx.box(r, Vector3(0, -0.047, 0.0), Vector3(0.006, 0.026, 0.004), m, 0.0015, Vector3(-10, 0, 0))
	Gfx.box(r, Vector3(0, -0.05, 0.0055), Vector3(0.0048, 0.024, 0.006), m, 0.0012, Vector3(15, 0, 0), "Trigger")
	Gfx.box(r, Vector3(-0.0175, -0.012, 0.045), Vector3(0.004, 0.012, 0.03), m, 0.001)
	# stock
	Gfx.cyl_z(r, 0, 0.012, 0.085, 0.22, 0.0125, 0.0125, an, 18)
	Gfx.box(r, Vector3(0, 0.002, 0.2), Vector3(0.034, 0.085, 0.13), pl, 0.012, Vector3(0, 0, 0))
	Gfx.box(r, Vector3(0, 0.044, 0.19), Vector3(0.03, 0.01, 0.11), pl, 0.004) # cheek weld
	Gfx.box(r, Vector3(0, -0.003, 0.267), Vector3(0.036, 0.095, 0.014), rubber(), 0.005)
	# charging handle + ejection port + bolt
	Gfx.box(r, Vector3(0, 0.058, 0.098), Vector3(0.03, 0.012, 0.022), m, 0.002)
	Gfx.box(r, Vector3(0.0178, 0.034, 0.0), Vector3(0.002, 0.026, 0.085), dk, 0.0005)
	var bolt := Node3D.new()
	bolt.name = "Bolt"
	r.add_child(bolt)
	Gfx.box(bolt, Vector3(0.0165, 0.034, -0.018), Vector3(0.003, 0.018, 0.04), m, 0.0008)
	Gfx.box(bolt, Vector3(0.0215, 0.038, 0.004), Vector3(0.007, 0.01, 0.014), m, 0.0015) # forward assist-ish
	Gfx.box(r, Vector3(0.0172, 0.003, -0.07), Vector3(0.002, 0.02, 0.02), dk, 0.0005)
	# sling mount
	Gfx.box(r, Vector3(-0.0255, 0.0, 0.0), Vector3(0.006, 0.012, 0.012), m, 0.002)
	# red-dot optic
	var op := Node3D.new()
	op.name = "Optic"
	op.position = Vector3(0, 0.0575, -0.03)
	r.add_child(op)
	Gfx.box(op, Vector3(0, 0.006, 0), Vector3(0.03, 0.012, 0.07), an, 0.002)
	Gfx.box(op, Vector3(0, 0.044, 0), Vector3(0.034, 0.005, 0.07), an, 0.0025)  # roof
	Gfx.box(op, Vector3(-0.0165, 0.025, 0), Vector3(0.004, 0.04, 0.07), an, 0.0025)
	Gfx.box(op, Vector3(0.0165, 0.025, 0), Vector3(0.004, 0.04, 0.07), an, 0.0025)
	Gfx.box(op, Vector3(0, 0.044, -0.034), Vector3(0.036, 0.012, 0.012), an, 0.002)
	var lens := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.027, 0.034)
	lens.mesh = q
	lens.material_override = glass_mat(Color(0.35, 0.65, 0.55, 1.0))
	lens.position = Vector3(0, 0.025, 0.012)
	lens.rotation_degrees = Vector3(0, 0, 0)
	lens.name = "Lens"
	op.add_child(lens)
	Gfx.marker(op, Vector3(0, 0.026, 0.02), "SightLocal")
	Gfx.marker(r, Vector3(0, 0.0575 + 0.026, -0.03 + 0.02), "Sight")
	Gfx.marker(r, Vector3(0, 0.022, -0.615), "Muzzle")
	Gfx.marker(r, Vector3(0.02, 0.035, 0.0), "Eject", Vector3(0, -90, 0))
	_grip_marker(r, Vector3(0.0, -0.075, 0.135), "RightGrip", basis_pistol_grip())
	_grip_marker(r, Vector3(0.0, -0.022, -0.26), "LeftGrip", basis_support_under())
	Gfx.marker(r, Vector3(0, -0.07, -0.012), "MagWell")


# ------------------------------------------------------------------ PISTOL
static func _move_imported_part(part: Node3D, new_parent: Node3D, source_root: Node3D) -> void:
	var preserved: Transform3D = source_root.transform * part.transform
	part.get_parent().remove_child(part)
	new_parent.add_child(part)
	part.transform = preserved


static func _pistol_from_polyhaven(r: Node3D) -> bool:
	var path := "res://assets/models/polyhaven/service_pistol/model.gltf"
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	var imported := packed.instantiate() as Node3D
	if imported == null:
		return false
	imported.name = "PolyHavenServicePistol"
	imported.rotation_degrees = Vector3(0, 90, 0)
	imported.position = Vector3(0, 0, 0.04)
	r.add_child(imported)
	for node in imported.find_children("*", "MeshInstance3D", true, false):
		var part_name := node.name.to_lower()
		if part_name.ends_with("_b") or part_name.contains("magazine_empty"):
			(node as MeshInstance3D).visible = false
	var slide_mesh := imported.get_node_or_null("service_pistol_slide_a") as Node3D
	if slide_mesh:
		var slide := Node3D.new()
		slide.name = "Slide"
		r.add_child(slide)
		_move_imported_part(slide_mesh, slide, imported)
	var magazine_mesh := imported.get_node_or_null("service_pistol_magazine_loaded") as Node3D
	if magazine_mesh:
		var magazine := Node3D.new()
		magazine.name = "Mag"
		r.add_child(magazine)
		_move_imported_part(magazine_mesh, magazine, imported)
	Gfx.marker(r, Vector3(0, 0.022, -0.135), "Muzzle")
	Gfx.marker(r, Vector3(0.014, 0.04, -0.02), "Eject", Vector3(0, -90, 0))
	Gfx.marker(r, Vector3(0, 0.078, 0.04), "Sight")
	_grip_marker(r, Vector3(-0.006, -0.04, 0.12), "RightGrip", basis_pistol_grip())
	_grip_marker(r, Vector3(-0.03, -0.05, 0.045), "LeftGrip", basis_support_side())
	Gfx.marker(r, Vector3(0, -0.06, 0.04), "MagWell")
	return true


static func _pistol(r: Node3D) -> void:
	if _pistol_from_polyhaven(r):
		return
	var m := metal()
	var pl := poly()
	var gr := grip_mat()
	var dk := dark()
	# frame
	Gfx.box(r, Vector3(0, -0.006, -0.03), Vector3(0.027, 0.026, 0.17), pl, 0.005)
	Gfx.box(r, Vector3(0, -0.0225, -0.095), Vector3(0.025, 0.012, 0.045), pl, 0.003)  # dust cover
	# rail on dust cover
	for i in 2:
		Gfx.box(r, Vector3(0, -0.0225, -0.093 - i * 0.012), Vector3(0.031, 0.003, 0.006), m, 0.0008)
	# grip
	var g := Node3D.new()
	g.position = Vector3(0, -0.012, 0.045)
	g.rotation_degrees = Vector3(-16, 0, 0)
	r.add_child(g)
	Gfx.box(g, Vector3(0, -0.047, 0), Vector3(0.029, 0.1, 0.046), gr, 0.009)
	Gfx.box(g, Vector3(0, -0.047, -0.0235), Vector3(0.024, 0.09, 0.002), pl, 0.0008)  # front strap checkering plate
	Gfx.box(g, Vector3(0, 0.0, 0.0), Vector3(0.03, 0.012, 0.05), pl, 0.004)
	var mag := Node3D.new()
	mag.name = "Mag"
	mag.position = Vector3(0, -0.095, 0.0)
	g.add_child(mag)
	Gfx.box(mag, Vector3(0, -0.012, 0), Vector3(0.028, 0.012, 0.047), m, 0.004)
	Gfx.box(mag, Vector3(0, 0.02, 0), Vector3(0.022, 0.05, 0.038), m, 0.002)
	# trigger group
	Gfx.box(r, Vector3(0, -0.04, -0.012), Vector3(0.005, 0.004, 0.065), pl, 0.0015)
	Gfx.box(r, Vector3(0, -0.028, -0.043), Vector3(0.005, 0.026, 0.005), pl, 0.0015)
	Gfx.box(r, Vector3(0, -0.026, -0.0105), Vector3(0.005, 0.02, 0.006), m, 0.001, Vector3(12, 0, 0), "Trigger")
	# slide
	var s := Node3D.new()
	s.name = "Slide"
	r.add_child(s)
	Gfx.box(s, Vector3(0, 0.0245, -0.04), Vector3(0.0255, 0.03, 0.2), metal(Color(0.9, 0.9, 0.92)), 0.0045)
	for i in 6:
		Gfx.box(s, Vector3(0, 0.0275, 0.04 - i * 0.0055 + 0.0), Vector3(0.0275, 0.026, 0.0016), dk, 0.0003)
	for i in 5:
		Gfx.box(s, Vector3(0, 0.0275, -0.1 - i * 0.0055 + 0.0), Vector3(0.0275, 0.026, 0.0016), dk, 0.0003)
	Gfx.box(s, Vector3(0.0128, 0.028, -0.03), Vector3(0.001, 0.016, 0.05), dk, 0.0003) # ejection port
	Gfx.box(s, Vector3(0, 0.042, -0.128), Vector3(0.008, 0.007, 0.01), m, 0.001)   # front sight
	Gfx.box(s, Vector3(0, 0.0425, 0.044), Vector3(0.015, 0.006, 0.012), m, 0.001)  # rear sight
	Gfx.box(s, Vector3(0, 0.0445, 0.044), Vector3(0.004, 0.0035, 0.0125), dk, 0.0003)
	Gfx.box(s, Vector3(0, 0.0445, -0.128), Vector3(0.0018, 0.004, 0.003), Gfx.flat(Color(0.9, 0.9, 0.9), 0, 0.5, Color(0.9, 0.9, 0.9), 0.4), 0.0003)
	Gfx.cyl_z(s, 0, 0.0245, -0.139, -0.145, 0.006, 0.006, dk, 16)
	Gfx.cyl_z(s, 0, 0.0245, -0.139, -0.1385, 0.0035, 0.0035, dk, 12)
	Gfx.marker(r, Vector3(0, 0.0245, -0.14), "Muzzle")
	Gfx.marker(r, Vector3(0.013, 0.03, -0.02), "Eject", Vector3(0, -90, 0))
	Gfx.marker(r, Vector3(0, 0.043, 0.044), "Sight")
	_grip_marker(r, Vector3(-0.006, -0.04, 0.12), "RightGrip", basis_pistol_grip())
	_grip_marker(r, Vector3(-0.03, -0.05, 0.045), "LeftGrip", basis_support_side())
	Gfx.marker(r, Vector3(0, -0.06, 0.04), "MagWell")


# ------------------------------------------------------------------ SHOTGUN
static func _shotgun(r: Node3D) -> void:
	var m := metal()
	var an := anodized(Color(0.12, 0.12, 0.13))
	var pl := poly()
	var dk := dark()
	var wood := Gfx.pbr("wood", 0.35, Color(0.7, 0.55, 0.45), 0.0, 0.8, 1.0, false, 0.6)
	# receiver
	Gfx.box(r, Vector3(0, 0.0, 0.0), Vector3(0.04, 0.064, 0.2), an, 0.006)
	Gfx.box(r, Vector3(0, 0.036, 0.0), Vector3(0.022, 0.006, 0.2), m, 0.0015)
	Gfx.box(r, Vector3(0.0205, 0.01, 0.0), Vector3(0.002, 0.02, 0.06), dk, 0.0005)
	# barrel with rib
	Gfx.cyl_z(r, 0, 0.018, -0.08, -0.6, 0.0128, 0.0128, m, 24)
	Gfx.box(r, Vector3(0, 0.0325, -0.34), Vector3(0.008, 0.004, 0.52), m, 0.001)
	Gfx.cyl_z(r, 0, 0.018, -0.6, -0.625, 0.0152, 0.0152, m, 24, "MuzzleBrake")
	Gfx.cyl_z(r, 0, 0.018, -0.6249, -0.6255, 0.0108, 0.0108, dk, 20)
	for i in 3:
		Gfx.box(r, Vector3(0, 0.018, -0.606 - i * 0.007), Vector3(0.034, 0.003, 0.0028), dk, 0.0005)
	Gfx.box(r, Vector3(0, 0.038, -0.6), Vector3(0.003, 0.012, 0.003), Gfx.flat(Color(1, 0.3, 0.1), 0, 0.5, Color(1, 0.35, 0.1), 0.6), 0.0004)  # bead
	# mag tube
	Gfx.cyl_z(r, 0, -0.012, -0.08, -0.52, 0.0115, 0.0115, m, 20)
	Gfx.cyl_z(r, 0, -0.012, -0.52, -0.535, 0.0135, 0.0135, an, 20)
	# pump forearm (animated)
	var pump := Node3D.new()
	pump.name = "Pump"
	r.add_child(pump)
	Gfx.box(pump, Vector3(0, -0.013, -0.27), Vector3(0.047, 0.05, 0.17), pl, 0.012)
	for i in 8:
		Gfx.box(pump, Vector3(0, -0.013, -0.2 - i * 0.017), Vector3(0.049, 0.044, 0.003), dk, 0.0008)
	# stock (wood-furniture look w/ tint) + pistol-grip style comb
	var stock := Node3D.new()
	r.add_child(stock)
	Gfx.box(stock, Vector3(0, -0.012, 0.19), Vector3(0.038, 0.075, 0.2), wood, 0.012, Vector3(-4, 0, 0))
	Gfx.box(stock, Vector3(0, -0.04, 0.3), Vector3(0.038, 0.1, 0.03), wood, 0.012, Vector3(-9, 0, 0))
	Gfx.box(stock, Vector3(0, -0.046, 0.317), Vector3(0.04, 0.105, 0.012), rubber(), 0.004, Vector3(-9, 0, 0))
	var gripn := Node3D.new()
	gripn.position = Vector3(0, -0.04, 0.085)
	gripn.rotation_degrees = Vector3(-14, 0, 0)
	r.add_child(gripn)
	Gfx.box(gripn, Vector3(0, -0.035, 0), Vector3(0.032, 0.09, 0.04), wood, 0.009)
	# trigger group
	Gfx.box(r, Vector3(0, -0.038, 0.03), Vector3(0.006, 0.004, 0.06), m, 0.0015)
	Gfx.box(r, Vector3(0, -0.026, 0.045), Vector3(0.005, 0.02, 0.006), m, 0.001, Vector3(12, 0, 0), "Trigger")
	# side saddle shells (left side)
	for i in 6:
		var sh := Node3D.new()
		sh.position = Vector3(-0.0235, 0.012 - (i % 2) * 0.0, 0.002 + i * 0.0 + (i - 3) * 0.0)
		sh.position = Vector3(-0.0235, 0.012, 0.075 - i * 0.025)
		r.add_child(sh)
		sh.rotation_degrees = Vector3(0, 0, 90)
		Gfx.cyl_y(sh, Vector3(0, 0.0, 0), 0.0105, 0.0105, 0.04, Gfx.flat(Color(0.7, 0.08, 0.06), 0.0, 0.35), 14)
		Gfx.cyl_y(sh, Vector3(0, -0.0225, 0), 0.0108, 0.0108, 0.012, brass(), 14)
	Gfx.box(r, Vector3(-0.0215, 0.012, 0.0), Vector3(0.002, 0.026, 0.16), an, 0.0008)
	# loading port flap
	Gfx.box(r, Vector3(0, -0.034, -0.01), Vector3(0.02, 0.006, 0.06), dk, 0.001)
	Gfx.marker(r, Vector3(0, 0.018, -0.625), "Muzzle")
	Gfx.marker(r, Vector3(0.02, 0.012, 0.0), "Eject", Vector3(0, -90, 0))
	Gfx.marker(r, Vector3(0, 0.04, -0.58), "Sight")
	_grip_marker(r, Vector3(-0.006, -0.07, 0.15), "RightGrip", basis_pistol_grip())
	_grip_marker(r, Vector3(0, -0.052, -0.225), "LeftGrip", basis_support_under())
	Gfx.marker(r, Vector3(0, -0.04, 0.0), "MagWell")


# ------------------------------------------------------------------ KNIFE
static func _knife(r: Node3D) -> void:
	var machete_path := "res://assets/models/polyhaven/machete/model.gltf"
	if ResourceLoader.exists(machete_path):
		var packed := load(machete_path) as PackedScene
		if packed:
			var visual := packed.instantiate() as Node3D
			if visual:
				visual.name = "PolyHavenMachete"
				visual.rotation_degrees = Vector3(-90, 0, 0)
				visual.scale = Vector3.ONE * 0.35
				r.add_child(visual)
				Gfx.marker(r, Vector3(0, 0, -0.18), "Tip")
				_grip_marker(r, Vector3(0.04, 0.03, 0.07), "RightGrip", basis_hammer())
				Gfx.marker(r, Vector3(0, 0, -0.08), "Sight")
				return
	var steel := Gfx.pbr("gunmetal", 0.25, Color(2.6, 2.6, 2.7), 1.0, 0.55, 0.3, false, 0.0)
	var blade_mesh := Gfx.blade([
		[-0.012, 0.017, -0.019], [-0.09, 0.0175, -0.0205], [-0.15, 0.016, -0.0165],
		[-0.195, 0.0095, -0.0085], [-0.225, -0.0005, -0.0005]], 0.0058)
	Gfx.mi(r, blade_mesh, steel, Vector3(0, 0, 0), Vector3.ZERO, "Blade")
	# serration / fuller
	Gfx.box(r, Vector3(0.0031, 0.004, -0.08), Vector3(0.0012, 0.006, 0.12), Gfx.flat(Color(0.05, 0.05, 0.055), 0.6, 0.4), 0.0004)
	Gfx.box(r, Vector3(-0.0031, 0.004, -0.08), Vector3(0.0012, 0.006, 0.12), Gfx.flat(Color(0.05, 0.05, 0.055), 0.6, 0.4), 0.0004)
	# guard
	Gfx.box(r, Vector3(0, -0.001, -0.006), Vector3(0.016, 0.062, 0.008), metal(), 0.002)
	# handle
	var g := grip_mat(Color(1.4, 1.4, 1.4))
	Gfx.box(r, Vector3(0, 0.0, 0.065), Vector3(0.026, 0.036, 0.12), g, 0.008)
	for i in 6:
		Gfx.box(r, Vector3(0, 0.0, 0.025 + i * 0.019), Vector3(0.028, 0.038, 0.004), rubber(), 0.0015)
	Gfx.box(r, Vector3(0, 0.0, 0.132), Vector3(0.022, 0.03, 0.012), metal(), 0.003)
	Gfx.box(r, Vector3(0, 0.0, 0.138), Vector3(0.006, 0.01, 0.004), dark(), 0.001)
	Gfx.marker(r, Vector3(0, 0, -0.2), "Tip")
	_grip_marker(r, Vector3(0.04, 0.03, 0.07), "RightGrip", basis_hammer())
	Gfx.marker(r, Vector3(0, 0.0, -0.1), "Sight")
