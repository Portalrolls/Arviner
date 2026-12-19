class_name MapYard
extends MapBase
## INDUSTRIAL YARD: sunset container yard with tanks, cranes, pipes and steam.


func _init() -> void:
	super()
	map_name = "INDUSTRIAL YARD"
	map_size = Vector2(90, 76)
	outdoors = true


func tank(pos: Vector3, r: float, h: float) -> void:
	var body := solid_cyl(pos + Vector3(0, h * 0.5, 0), r, h, Gfx.pbr("metal_plate", 2.0, Color(0.72, 0.7, 0.66), 0.7, 0.7), "metal", 32)
	var dome := SphereMesh.new()
	dome.radius = r
	dome.height = r * 0.6
	dome.is_hemisphere = true
	deco(body, dome, Gfx.pbr("metal_plate", 2.0, Color(0.72, 0.7, 0.66), 0.7, 0.7), Vector3(0, h * 0.5, 0))
	var ring := CylinderMesh.new()
	ring.top_radius = r + 0.04
	ring.bottom_radius = r + 0.04
	ring.height = 0.14
	ring.radial_segments = 32
	for y in [-h * 0.3, 0.0, h * 0.3]:
		deco(body, ring, Gfx.flat(Color(0.35, 0.12, 0.08), 0.6, 0.6), Vector3(0, y, 0))


func crane(pos: Vector3) -> void:
	var steel := Gfx.pbr("metal_plate", 1.0, Color(0.85, 0.55, 0.1), 0.6, 0.7)
	for x in [-5.0, 5.0]:
		for z in [-2.0, 2.0]:
			solid(pos + Vector3(x, 6.0, z), Vector3(0.4, 12.0, 0.4), steel, "metal", Vector3.ZERO, true)
	solid(pos + Vector3(0, 12.2, -2), Vector3(11, 0.6, 0.6), steel, "metal")
	solid(pos + Vector3(0, 12.2, 2), Vector3(11, 0.6, 0.6), steel, "metal")
	solid(pos + Vector3(0, 12.2, 0), Vector3(0.8, 0.6, 5), steel, "metal")
	var hook := Node3D.new()
	hook.position = pos + Vector3(0, 8.5, 0)
	add_child(hook)
	deco(hook, Gfx.rbox(Vector3(0.1, 7.0, 0.1), 0.02, 1), Gfx.flat(Color(0.1, 0.1, 0.1), 0.8, 0.5), Vector3(0, 2.0, 0))
	deco(hook, Gfx.rbox(Vector3(0.5, 0.5, 0.5), 0.1, 2), Gfx.flat(Color(0.8, 0.7, 0.1), 0.6, 0.5), Vector3(0, -1.5, 0))
	var a := MicroAnim.new()
	a.mode = MicroAnim.Mode.SWAY
	a.speed = 0.5
	a.amp = 0.5
	add_child(a)
	a.position = pos + Vector3(0, 12.0, 0)
	hook.reparent(a, true)


func build() -> void:
	var gravel := Gfx.pbr("gravel", 3.0, Color(0.8, 0.77, 0.72), 0.0, 0.85, 1.4)
	var conc := Gfx.pbr("concrete", 3.0, Color(0.7, 0.68, 0.64))
	var grey := Gfx.pbr("concrete", 2.0, Color(0.55, 0.55, 0.57))
	var W := 45.0
	var L := 38.0
	ground(Vector3.ZERO, Vector2(W * 2, L * 2), gravel, "dirt")
	# paved lanes
	solid(Vector3(0, 0.02, 0), Vector3(10, 0.05, L * 2), conc, "concrete", Vector3.ZERO, false)
	solid(Vector3(0, 0.03, 0), Vector3(W * 2, 0.05, 8), conc, "concrete", Vector3.ZERO, false)
	wall(Vector2(-W, -L), Vector2(W, -L), 5.0, 0.6, Gfx.pbr("corrugated", 1.5, Color(0.5, 0.5, 0.55), 0.5, 0.8), [[43.0, 47.0, 0.0, 4.2]])
	wall(Vector2(W, -L), Vector2(W, L), 5.0, 0.6, grey)
	wall(Vector2(W, L), Vector2(-W, L), 5.0, 0.6, Gfx.pbr("corrugated", 1.5, Color(0.5, 0.5, 0.55), 0.5, 0.8))
	wall(Vector2(-W, L), Vector2(-W, -L), 5.0, 0.6, grey)
	var cols := [Color(0.7, 0.22, 0.14), Color(0.15, 0.32, 0.5), Color(0.2, 0.45, 0.28), Color(0.75, 0.55, 0.12), Color(0.5, 0.5, 0.55), Color(0.5, 0.15, 0.3)]
	# container maze
	var layout := [
		[-30, -26, 0, 1], [-30, -18, 0, 2], [-22, -22, 90, 1], [-14, -28, 0, 1], [14, -28, 0, 2], [22, -24, 90, 1], [30, -18, 0, 1],
		[-30, 10, 0, 1], [-30, 18, 0, 2], [-22, 22, 90, 1], [-14, 26, 0, 1], [14, 26, 0, 1], [22, 20, 90, 2], [30, 12, 0, 1],
		[-18, -6, 90, 1], [18, 6, 90, 1], [-24, 2, 0, 1], [24, -2, 0, 1], [-8, -14, 0, 1], [8, 14, 0, 1],
		[-38, 0, 0, 2], [38, 0, 0, 2]]
	var i := 0
	for l in layout:
		container(Vector3(l[0], 0, l[1]), l[2], cols[i % cols.size()], l[3])
		i += 1
	# tanks
	tank(Vector3(-12, 0, 0), 3.2, 8.0)
	tank(Vector3(-12, 0, 8), 3.2, 8.0)
	tank(Vector3(13, 0, -10), 2.6, 6.0)
	# crane + sheds
	crane(Vector3(0, 0, -14))
	solid(Vector3(34, 2.0, -6), Vector3(10, 4.0, 8), Gfx.pbr("corrugated", 1.5, Color(0.45, 0.5, 0.52), 0.5, 0.8), "metal")
	solid(Vector3(-34, 2.0, 30), Vector3(10, 4.0, 7), Gfx.pbr("corrugated", 1.5, Color(0.45, 0.5, 0.52), 0.5, 0.8), "metal")
	# cover bits
	for p in [Vector3(-5, 0, 6), Vector3(6, 0, -3), Vector3(-2, 0, 18), Vector3(3, 0, -24)]:
		jersey(p, rng.randf_range(0, 90))
	for p in [Vector3(-6, 0, -4), Vector3(8, 0, 10), Vector3(0, 0, 4), Vector3(20, 0, -14)]:
		pallet(p, rng.randf_range(-20, 20), 2)
	for p in [Vector3(4, 0, -6), Vector3(5.1, 0, -6.6), Vector3(-17, 0, 14), Vector3(-18, 0, 14.6), Vector3(25, 0, 12)]:
		barrel(p, cols[rng.randi() % cols.size()])
	sandbags(Vector3(-4, 0, -20), 0, 3.0)
	sandbags(Vector3(8, 0, 22), 15, 3.0)
	car(Vector3(14, 0, 14), 40.0, Color(0.7, 0.7, 0.72))
	# pipes and steam
	pipe_run(Vector3(-12, 7.2, 0), Vector3(-12, 7.2, 8), 0.3, Color(0.6, 0.4, 0.2))
	pipe_run(Vector3(-12, 0.3, 4), Vector3(13, 0.3, -10), 0.22, Color(0.5, 0.5, 0.55))
	steam_vent(Vector3(-9, 0.1, 4))
	steam_vent(Vector3(16, 0.1, -8))
	steam_vent(Vector3(34, 4.1, -10))
	# lights: tall floodlights + flickering warning lamps
	for p in [Vector3(-20, 0, -4), Vector3(20, 0, 4), Vector3(0, 0, 28), Vector3(0, 0, -30)]:
		solid_cyl(p + Vector3(0, 5.0, 0), 0.12, 10.0, Gfx.pbr("metal_plate", 1.0, Color(0.3, 0.32, 0.35), 0.8, 0.6), "metal", 10)
		var f := lamp(p + Vector3(0, 10.2, 0.0), Color(1.0, 0.9, 0.7), 22.0, 28.0, false, rng.randf() < 0.3, true, true)
	for p in [Vector3(-22, 4.0, -10), Vector3(24, 4.0, -10), Vector3(0, 12.6, -14)]:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.25, 0.1)
		o.light_energy = 3.0
		o.omni_range = 7.0
		o.position = p
		add_child(o)
		var a := MicroAnim.new()
		a.mode = MicroAnim.Mode.BLINK
		a.light = o
		a.base_energy = 3.0
		add_child(a)
	banner(Vector3(34, 4.4, -1.5), Vector2(1.2, 2.2), Color(0.7, 0.4, 0.1))
	dust_motes(Vector3(0, 3.0, 0), Vector3(W - 5, 3.0, L - 5), 220)
	puddle(Vector3(-3, 0, 10), Vector2(4, 3), 10)
	puddle(Vector3(18, 0, -16), Vector2(3, 5), 80)
	puddle(Vector3(0, 0, -6), Vector2(5, 2.4), 0)
	spawn_points("BLUE", Vector3(0, 0, 32), Vector2(10, 3), 6, 0.0)
	spawn_points("RED", Vector3(0, 0, -33), Vector2(10, 3), 6, PI)
	for p in [Vector3(-4, 0, 0), Vector3(4, 0, 0), Vector3(-26, 0, 0), Vector3(26, 0, 0), Vector3(-26, 0, 20), Vector3(26, 0, -20), Vector3(0, 0, 14), Vector3(0, 0, -20), Vector3(-26, 0, -20), Vector3(26, 0, 20)]:
		patrol.append(p)
	add_sky_env(Color(0.18, 0.32, 0.6), Color(1.0, 0.62, 0.35), Color(0.12, 0.1, 0.09), 1.9, Vector3(-14, -35, 0), Color(1.0, 0.68, 0.4), 1.0, 0.004, Color(0.9, 0.62, 0.45), 1.0)
