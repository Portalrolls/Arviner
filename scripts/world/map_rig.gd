class_name MapRig
extends MapBase
## TRAINING RIG: indoor test hall with firing lanes, cover course, medical corner and moving targets.

var rig_targets: Array = []        # Vector3 positions for stationary dummies
var moving_targets: Array = []


func _init() -> void:
	super()
	map_name = "TRAINING RIG"
	map_size = Vector2(46, 62)


func build() -> void:
	var W := 23.0
	var L := 31.0
	var H := 7.0
	var floor_m := Gfx.pbr("tile", 2.0, Color(0.78, 0.8, 0.82), 0.0, 0.55, 0.8)
	var wall_m := Gfx.pbr("plaster", 3.0, Color(0.82, 0.84, 0.86))
	var dark_m := Gfx.pbr("concrete", 2.0, Color(0.55, 0.58, 0.6))
	var steel := Gfx.pbr("metal_plate", 1.0, Color(0.55, 0.6, 0.65), 0.8, 0.55)
	var diamond := Gfx.pbr("diamond_plate", 1.0, Color(0.7, 0.72, 0.75), 0.8, 0.6)
	ground(Vector3.ZERO, Vector2(W * 2, L * 2), floor_m, "concrete")
	solid(Vector3(0, H + 0.2, 0), Vector3(W * 2 + 2, 0.4, L * 2 + 2), dark_m, "concrete")
	wall(Vector2(-W, -L), Vector2(W, -L), H, 0.5, wall_m)
	wall(Vector2(W, -L), Vector2(W, L), H, 0.5, wall_m)
	wall(Vector2(W, L), Vector2(-W, L), H, 0.5, wall_m)
	wall(Vector2(-W, L), Vector2(-W, -L), H, 0.5, wall_m)
	# wainscot stripe + hazard band
	for z in [-L + 0.27, L - 0.27]:
		solid(Vector3(0, 1.0, z), Vector3(W * 2, 0.5, 0.06), Gfx.flat(Color(0.95, 0.75, 0.1), 0.0, 0.6), "concrete", Vector3.ZERO, false)
	for x in [-W + 0.27, W - 0.27]:
		solid(Vector3(x, 1.0, 0), Vector3(0.06, 0.5, L * 2), Gfx.flat(Color(0.95, 0.75, 0.1), 0.0, 0.6), "concrete", Vector3.ZERO, false)
	# firing line
	solid(Vector3(0, 0.03, 20), Vector3(W * 2 - 2, 0.06, 0.25), Gfx.flat(Color(0.95, 0.9, 0.2), 0, 0.5, Color(1, 0.9, 0.2), 0.3), "concrete", Vector3.ZERO, false)
	# lane dividers + distance markers
	for i in range(-3, 4):
		var x := i * 5.5 + 2.75
		if absf(x) > W - 2:
			continue
		for z in [14.0, 4.0, -6.0]:
			solid(Vector3(x - 2.75, 0.65, z + 0.0), Vector3(0.15, 1.3, 7.0), steel, "metal")
	for d in [5, 10, 15, 20, 30, 40]:
		var lab := Label3D.new()
		lab.text = "%dm" % d
		lab.font_size = 160
		lab.pixel_size = 0.004
		lab.rotation_degrees = Vector3(-90, 0, 0)
		lab.position = Vector3(-W + 3.0, 0.04, 20.0 - d)
		lab.modulate = Color(1, 0.95, 0.5)
		add_child(lab)
	# stationary rig dummies (bots, frozen): lane x positions, distances
	for i in 5:
		var x := -16.0 + i * 8.0
		rig_targets.append(Vector3(x, 0.0, 5.0 - i * 3.0))
	rig_targets.append(Vector3(-4.0, 0, -18.0))
	rig_targets.append(Vector3(4.0, 0, -22.0))
	moving_targets.append(Vector3(0.0, 0, -10.0))
	moving_targets.append(Vector3(-10.0, 0, -14.0))
	# mid cover course
	for p in [Vector3(-8, 0, -4), Vector3(8, 0, -6), Vector3(0, 0, -12)]:
		jersey(p, 90.0 if p.x != 0 else 0.0)
	crate(Vector3(-13, 0, -10), 1.2, 15, 0)
	crate(Vector3(-13, 1.2, -10), 1.0, 40, 0)
	crate(Vector3(12.5, 0, -12), 1.3, 0, 1)
	crate(Vector3(14.0, 0, -11), 1.0, 20, 0)
	sandbags(Vector3(-4, 0, -9), 0, 3.0)
	sandbags(Vector3(5, 0, -16), 20, 3.0)
	barrel(Vector3(18, 0, -2), Color(0.7, 0.2, 0.15))
	barrel(Vector3(19, 0, -2.8), Color(0.2, 0.35, 0.55))
	barrel(Vector3(18.4, 0, -3.8), Color(0.7, 0.55, 0.1))
	# window wall obstacle (CQB room)
	wall(Vector2(-W + 2, -24), Vector2(-4, -24), 3.2, 0.3, dark_m, [[5.0, 6.6, 0.0, 2.3], [11.0, 12.3, 0.9, 2.2]])
	wall(Vector2(-W + 2, -24), Vector2(-W + 2, -31), 3.2, 0.3, dark_m)
	wall(Vector2(-4, -24), Vector2(-4, -31), 3.2, 0.3, dark_m, [[2.0, 3.0, 0.0, 2.3]])
	solid(Vector3(-13.0, 3.3, -27.5), Vector3(W - 6.0, 0.2, 7.2), dark_m)
	# raised platform with stairs (vertical shooting)
	solid(Vector3(16.5, 0.6, -24), Vector3(10, 1.2, 10), diamond, "metal")
	stairs(Vector3(11.0, 0.0, -19.0), Vector3(1, 0, 0), 6, 0.2, 0.35, 2.0, diamond)
	solid(Vector3(16.5, 1.9, -29.5), Vector3(10, 2.6, 0.2), steel, "metal")
	# medical corner
	solid(Vector3(-W + 1.2, 1.0, 22), Vector3(0.8, 2.0, 3.0), Gfx.pbr("plaster", 1.0, Color(0.9, 0.92, 0.95)), "metal")
	var cross := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.6, 0.18)
	cross.mesh = bm
	cross.material_override = Gfx.flat(Color(0.85, 0.05, 0.05), 0, 0.5, Color(0.9, 0.05, 0.05), 1.0)
	cross.position = Vector3(-W + 1.6, 1.4, 22)
	add_child(cross)
	var cross2 := cross.duplicate() as MeshInstance3D
	cross2.rotation_degrees.x = 90
	add_child(cross2)
	# sign
	var sign_l := Label3D.new()
	sign_l.text = "ARVINER  //  TRAINING RIG"
	sign_l.font_size = 300
	sign_l.pixel_size = 0.006
	sign_l.position = Vector3(0, 4.6, -L + 0.4)
	sign_l.modulate = Color(0.95, 0.95, 0.9)
	sign_l.outline_modulate = Color(0.05, 0.05, 0.05)
	add_child(sign_l)
	var sub := Label3D.new()
	sub.text = "F2: DEV PANEL    F3: X-RAY    B: MEDICAL    G: GRENADE"
	sub.font_size = 120
	sub.pixel_size = 0.006
	sub.position = Vector3(0, 3.6, -L + 0.4)
	sub.modulate = Color(0.95, 0.75, 0.15)
	add_child(sub)
	# ceiling trusses + lights + fans
	for z in range(-24, 28, 8):
		solid(Vector3(0, H - 0.4, z), Vector3(W * 2, 0.3, 0.3), steel, "metal", Vector3.ZERO, false)
	for x in range(-18, 19, 9):
		solid(Vector3(x, H - 0.8, 0), Vector3(0.25, 0.25, L * 2), steel, "metal", Vector3.ZERO, false)
	for z in range(-24, 25, 12):
		for x in [-14, 0, 14]:
			lamp(Vector3(x, H - 0.7, z), Color(1.0, 0.96, 0.9), 9.0, 18.0, false, (x == 14 and z == 0), true, true)
	fan(Vector3(-10, H - 1.6, 10), 1.2, 3.0)
	fan(Vector3(10, H - 1.6, -10), 1.2, 2.4)
	for z in range(-20, 24, 10):
		pipe_run(Vector3(-W + 1.0, H - 1.2, z), Vector3(W - 1.0, H - 1.2, z), 0.12)
	hanging_cable(Vector3(-6, H - 0.6, 14), Vector3(6, H - 0.6, 14), 0.8)
	banner(Vector3(0, H - 1.2, -8), Vector2(2.4, 1.5), Color(0.5, 0.1, 0.1), 0)
	dust_motes(Vector3(0, 3.2, 0), Vector3(W - 2, 3.0, L - 2), 300)
	steam_vent(Vector3(W - 2, 0.05, 14))
	# spawns
	spawn_points("BLUE", Vector3(0, 0, 25), Vector2(10, 3), 6, 0.0)
	spawn_points("RED", Vector3(0, 0, -27), Vector2(14, 2), 6, PI)
	for p in [Vector3(-14, 0, 8), Vector3(14, 0, 8), Vector3(-14, 0, -8), Vector3(14, 0, -8), Vector3(0, 0, -6), Vector3(0, 0, 8), Vector3(-6, 0, -20), Vector3(6, 0, -20)]:
		patrol.append(p)
	add_sky_env(Color(0.5, 0.55, 0.62), Color(0.8, 0.82, 0.85), Color(0.3, 0.3, 0.32), 0.0, Vector3.ZERO, Color.WHITE, 1.15, 0.0, Color.WHITE, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.88, 0.95)
	env.ambient_light_energy = 0.8
