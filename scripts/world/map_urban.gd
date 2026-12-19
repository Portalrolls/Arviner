class_name MapUrban
extends MapBase
## URBAN BLOCK: rainy dusk street fight with buildings, cars, neon and puddles.


func _init() -> void:
	super()
	map_name = "URBAN BLOCK"
	map_size = Vector2(80, 70)
	outdoors = true
	rain = true


func building(cx: float, cz: float, w: float, d: float, h: float, mat: Material, door_side: String = "S", extra_door: String = "") -> void:
	var x0 := cx - w * 0.5
	var x1 := cx + w * 0.5
	var z0 := cz - d * 0.5
	var z1 := cz + d * 0.5
	var sides := {
		"N": [Vector2(x0, z0), Vector2(x1, z0), w], "E": [Vector2(x1, z0), Vector2(x1, z1), d],
		"S": [Vector2(x1, z1), Vector2(x0, z1), w], "W": [Vector2(x0, z1), Vector2(x0, z0), d]}
	for k in sides:
		var s: Array = sides[k]
		var len: float = s[2]
		var ops: Array = []
		var win_t := 2.5
		while win_t + 1.6 < len - 1.0:
			ops.append([win_t, win_t + 1.6, 1.0, 2.4])
			win_t += 4.0
		if k == door_side or k == extra_door:
			var mid := len * 0.5
			var filtered: Array = []
			for o in ops:
				if o[1] < mid - 1.4 or o[0] > mid + 1.4:
					filtered.append(o)
			ops = filtered
			ops.append([mid - 0.9, mid + 0.9, 0.0, 2.4])
		wall(s[0], s[1], h, 0.4, mat, ops)
	solid(Vector3(cx, h + 0.15, cz), Vector3(w + 0.6, 0.3, d + 0.6), Gfx.pbr("concrete", 2.0, Color(0.5, 0.5, 0.52)), "concrete")
	solid(Vector3(cx, 0.08, cz), Vector3(w - 0.4, 0.16, d - 0.4), Gfx.pbr("tile", 2.0, Color(0.6, 0.6, 0.6)), "concrete", Vector3.ZERO, false)
	# interior fittings
	lamp(Vector3(cx, 2.8, cz), Color(1.0, 0.82, 0.55), 3.5, 9.0, false, rng.randf() < 0.3, true)
	crate(Vector3(x0 + 1.4, 0.16, z0 + 1.4), 1.0, 20, 0)
	if w > 9.0:
		solid(Vector3(cx, 0.55, cz + d * 0.2), Vector3(2.8, 1.1, 0.7), Gfx.pbr("wood", 0.8, Color(0.7, 0.55, 0.4)), "wood")


func lamp_post(pos: Vector3, rot_y: float = 0.0) -> void:
	solid_cyl(pos + Vector3(0, 3.0, 0), 0.07, 6.0, Gfx.pbr("metal_plate", 1.0, Color(0.2, 0.22, 0.25), 0.8, 0.6), "metal", 10)
	var arm_pos := pos + Vector3(0.0, 6.0, 0.0)
	var head := Vector3(0.8, 0, 0).rotated(Vector3.UP, deg_to_rad(rot_y))
	lamp(arm_pos + head, Color(1.0, 0.78, 0.45), 14.0, 16.0, false, rng.randf() < 0.25, false, true)
	var m := MeshInstance3D.new()
	m.mesh = Gfx.rbox(Vector3(0.7, 0.07, 0.25), 0.02, 2)
	m.material_override = Gfx.flat(Color(1.0, 0.82, 0.5), 0, 0.3, Color(1.0, 0.8, 0.5), 4.0)
	m.position = arm_pos + head + Vector3(0, 0.1, 0)
	m.rotation_degrees.y = rot_y
	add_child(m)


func neon(pos: Vector3, text: String, color: Color, rot_y: float = 0.0, flick: bool = true) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 220
	l.pixel_size = 0.006
	l.modulate = color
	l.outline_modulate = color.darkened(0.6)
	l.outline_size = 14
	l.shaded = false
	l.double_sided = true
	l.position = pos
	l.rotation_degrees.y = rot_y
	add_child(l)
	var o := OmniLight3D.new()
	o.light_color = color
	o.light_energy = 3.0
	o.omni_range = 9.0
	o.position = pos + Vector3(0, 0, 0.5).rotated(Vector3.UP, deg_to_rad(rot_y))
	add_child(o)
	if flick:
		var a := MicroAnim.new()
		a.mode = MicroAnim.Mode.FLICKER
		a.light = o
		a.base_energy = 3.0
		add_child(a)


func build() -> void:
	var asphalt := Gfx.pbr("asphalt", 3.0, Color(0.7, 0.7, 0.72), 0.0, 0.6, 1.2)
	var walk := Gfx.pbr("concrete", 2.0, Color(0.7, 0.7, 0.7))
	var brick := Gfx.pbr("brick", 2.0, Color(0.9, 0.75, 0.68))
	var plaster := Gfx.pbr("plaster", 3.0, Color(0.75, 0.72, 0.65))
	var grey := Gfx.pbr("concrete", 2.0, Color(0.6, 0.62, 0.65))
	var W := 40.0
	var L := 35.0
	ground(Vector3.ZERO, Vector2(W * 2, L * 2), asphalt, "concrete")
	# lane markings
	for z in range(-32, 33, 6):
		solid(Vector3(0, 0.006, z), Vector3(0.2, 0.01, 3.0), Gfx.flat(Color(0.9, 0.85, 0.5), 0, 0.7), "concrete", Vector3.ZERO, false)
	for x in range(-38, 39, 6):
		solid(Vector3(x, 0.006, 0), Vector3(3.0, 0.01, 0.2), Gfx.flat(Color(0.9, 0.85, 0.5), 0, 0.7), "concrete", Vector3.ZERO, false)
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		solid(Vector3(s.x * 24, 0.08, s.y * 20), Vector3(32, 0.16, 26), walk, "concrete")
	# boundary walls
	wall(Vector2(-W, -L), Vector2(W, -L), 6.0, 0.6, grey)
	wall(Vector2(W, -L), Vector2(W, L), 6.0, 0.6, grey)
	wall(Vector2(W, L), Vector2(-W, L), 6.0, 0.6, grey)
	wall(Vector2(-W, L), Vector2(-W, -L), 6.0, 0.6, grey)
	# buildings in four blocks
	building(-26, -22, 16, 13, 8.0, brick, "E", "S")
	building(26, -22, 15, 12, 10.0, plaster, "W", "S")
	building(-26, 22, 14, 12, 7.0, plaster, "N", "E")
	building(27, 22, 16, 13, 9.0, brick, "N", "W")
	building(-26, 2, 10, 8, 6.0, grey, "E")
	building(26, 2, 10, 8, 6.0, grey, "W")
	# street furniture
	car(Vector3(-6, 0, 10), 8.0, Color(0.55, 0.1, 0.1))
	car(Vector3(7, 0, -9), -170.0, Color(0.12, 0.2, 0.35))
	car(Vector3(-3, 0, -20), 92.0, Color(0.7, 0.7, 0.72))
	car(Vector3(4.5, 0, 22), -8.0, Color(0.1, 0.1, 0.12))
	car(Vector3(16, 0, -2), 30.0, Color(0.5, 0.4, 0.1))
	jersey(Vector3(0, 0, 0), 0.0)
	jersey(Vector3(0, 0, 2.4), 0.0)
	jersey(Vector3(-12, 0, -2), 90.0)
	jersey(Vector3(13, 0, 6), 90.0)
	sandbags(Vector3(2, 0, -14), 10, 3.0)
	sandbags(Vector3(-8, 0, 17), -15, 3.0)
	dumpster(Vector3(-16, 0, 14), 90.0)
	dumpster(Vector3(14, 0, -15), 0.0)
	for p in [Vector3(-10, 0, -8), Vector3(9, 0, 13), Vector3(-14, 0, -14), Vector3(12, 0, -24)]:
		crate(p, 1.1, rng.randf_range(0, 45), 0)
	for p in [Vector3(-14.5, 0, 8), Vector3(18.5, 0, 12), Vector3(-9, 0, -28)]:
		barrel(p, Color(0.2, 0.4, 0.3))
	# lamps
	for z in [-26.0, -10.0, 10.0, 26.0]:
		lamp_post(Vector3(-9.5, 0, z), 0.0)
		lamp_post(Vector3(9.5, 0, z), 180.0)
	neon(Vector3(-17.9, 5.2, -22), "HOTEL", Color(1.0, 0.2, 0.35), 90.0)
	neon(Vector3(17.9, 4.6, 22), "NOODLES", Color(0.2, 0.9, 1.0), -90.0, false)
	neon(Vector3(-18.0, 3.8, 2), "24H", Color(0.3, 1.0, 0.5), 90.0)
	hanging_cable(Vector3(-18, 7.0, 0), Vector3(18, 7.0, 3), 1.6)
	hanging_cable(Vector3(-18, 6.5, 12), Vector3(18, 6.8, 9), 1.4)
	banner(Vector3(-9.0, 6.5, 0), Vector2(0.9, 2.0), Color(0.5, 0.1, 0.1), 90.0)
	steam_vent(Vector3(3, 0.05, 6))
	steam_vent(Vector3(-5, 0.05, -26))
	# puddles
	for pdef in [[Vector3(-3, 0, 4), Vector2(5, 3)], [Vector3(6, 0, -3), Vector2(4, 3.5)], [Vector3(-8, 0, -14), Vector2(5, 2.5)], [Vector3(2, 0, 18), Vector2(6, 3)], [Vector3(10, 0, -20), Vector2(4, 2)]]:
		puddle(pdef[0], pdef[1], rng.randf_range(0, 90), 1.0)
	make_rain(Vector3(0, 18, 0), Vector3(W, 10, L))
	# spawns / patrol
	spawn_points("BLUE", Vector3(0, 0, 30), Vector2(10, 3), 6, 0.0)
	spawn_points("RED", Vector3(0, 0, -30), Vector2(10, 3), 6, PI)
	for p in [Vector3(-4, 0, 0), Vector3(5, 0, 12), Vector3(-6, 0, -12), Vector3(8, 0, -6), Vector3(-26, 0, -14), Vector3(26, 0, -14), Vector3(-26, 0, 14), Vector3(26, 0, 14), Vector3(0, 0, 20), Vector3(0, 0, -20), Vector3(-24, 0, 2), Vector3(24, 0, 2)]:
		patrol.append(p)
	add_sky_env(Color(0.1, 0.13, 0.2), Color(0.38, 0.32, 0.34), Color(0.06, 0.06, 0.07), 0.35, Vector3(-18, -50, 0), Color(0.7, 0.75, 1.0), 0.8, 0.012, Color(0.3, 0.33, 0.4), 1.0)
