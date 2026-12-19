class_name MapValley
extends MapBase
## VALLEY OUTPOST: bright daylight forest outpost with a cabin, watch tower, trenches, rocks and pines.

var bomb_sites: Array = [Vector3(-18, 0, -14), Vector3(22, 0, -28)]


func _init() -> void:
	super()
	map_name = "VALLEY OUTPOST"
	map_size = Vector2(110, 96)
	outdoors = true


func tree(pos: Vector3, h: float) -> void:
	var bark := Gfx.pbr("wood", 0.5, Color(0.45, 0.33, 0.24), 0.0, 0.9)
	solid_cyl(pos + Vector3(0, h * 0.25, 0), 0.26, h * 0.5, bark, "dirt", 8)
	var needles := Gfx.pbr("grass", 1.0, Color(0.16, 0.3, 0.17), 0.0, 0.9)
	for i in 5:
		var c := CylinderMesh.new()
		var k := 1.0 - float(i) / 5.0
		c.bottom_radius = 0.7 + 2.1 * k * (h / 9.0)
		c.top_radius = 0.0
		c.height = h * 0.34
		c.radial_segments = 10
		c.rings = 1
		deco(self, c, needles, pos + Vector3(0, h * (0.28 + i * 0.14), 0))


func rock(pos: Vector3, s: float, rot: float) -> void:
	var m := Gfx.pbr("gravel", 1.5, Color(0.55, 0.55, 0.52), 0.0, 0.95, 1.5)
	solid(pos + Vector3(0, s * 0.45, 0), Vector3(s * 1.5, s * 0.9, s * 1.1), m, "concrete", Vector3(rng.randf_range(-6, 6), rot, rng.randf_range(-6, 6)))
	solid(pos + Vector3(s * 0.5, s * 0.3, s * 0.4), Vector3(s * 0.9, s * 0.6, s * 0.8), m, "concrete", Vector3(0, rot + 30, 0))


func fence(a: Vector3, b: Vector3) -> void:
	var wood := Gfx.pbr("wood", 0.6, Color(0.6, 0.5, 0.4))
	var n := int(a.distance_to(b) / 2.0)
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(maxi(n, 1)))
		deco(self, Gfx.rbox(Vector3(0.14, 1.2, 0.14), 0.01, 1), wood, p + Vector3(0, 0.6, 0))
	var mid := (a + b) * 0.5
	var sb := solid(mid + Vector3(0, 0.95, 0), Vector3(a.distance_to(b), 0.12, 0.06), wood, "wood", Vector3.ZERO, false)
	sb.look_at_from_position(sb.position, b + Vector3(0, 0.95, 0), Vector3.UP)
	sb.rotate_object_local(Vector3.UP, PI * 0.5)
	solid(mid + Vector3(0, 0.55, 0), Vector3(0.05, 0.1, a.distance_to(b)), wood, "wood", Vector3(0, rad_to_deg(atan2(b.x - a.x, b.z - a.z)), 0), false)


func cabin(c: Vector3) -> void:
	var logs := Gfx.pbr("wood", 1.0, Color(0.55, 0.4, 0.28))
	var w := 9.0
	var l := 7.0
	var h := 3.0
	wall(Vector2(c.x - w / 2, c.z - l / 2), Vector2(c.x + w / 2, c.z - l / 2), h, 0.35, logs, [[3.5, 5.2, 0.0, 2.2]], "wood")
	wall(Vector2(c.x + w / 2, c.z - l / 2), Vector2(c.x + w / 2, c.z + l / 2), h, 0.35, logs, [[2.0, 3.6, 1.0, 2.2]], "wood")
	wall(Vector2(c.x + w / 2, c.z + l / 2), Vector2(c.x - w / 2, c.z + l / 2), h, 0.35, logs, [[3.5, 5.2, 0.0, 2.2]], "wood")
	wall(Vector2(c.x - w / 2, c.z + l / 2), Vector2(c.x - w / 2, c.z - l / 2), h, 0.35, logs, [[2.0, 3.6, 1.0, 2.2]], "wood")
	solid(c + Vector3(0, h + 0.15, 0), Vector3(w + 0.8, 0.3, l + 0.8), Gfx.pbr("corrugated", 1.0, Color(0.35, 0.18, 0.14), 0.4, 0.8), "metal")
	solid(c + Vector3(0, 0.05, 0), Vector3(w - 0.3, 0.1, l - 0.3), Gfx.pbr("wood", 0.8, Color(0.45, 0.35, 0.28)), "wood", Vector3.ZERO, false)
	lamp(c + Vector3(0, h - 0.3, 0), Color(1.0, 0.82, 0.55), 4.5, 10.0, true, false, true)
	crate(c + Vector3(-3.0, 0, -2.0), 1.0, 20.0)
	crate(c + Vector3(3.0, 0, 2.0), 0.9, 10.0)
	shelf(c + Vector3(-3.2, 0, 2.8), 2.2, 0.0, 3, true)


func tower(c: Vector3) -> void:
	var steel := Gfx.pbr("wood", 0.8, Color(0.5, 0.4, 0.3))
	for x in [-1.8, 1.8]:
		for z in [-1.8, 1.8]:
			solid(c + Vector3(x, 3.5, z), Vector3(0.3, 7.0, 0.3), steel, "wood", Vector3.ZERO, true)
	solid(c + Vector3(0, 7.0, 0), Vector3(4.4, 0.25, 4.4), steel, "wood")
	for s in [-1.0, 1.0]:
		solid(c + Vector3(s * 2.1, 7.6, 0), Vector3(0.12, 1.0, 4.4), steel, "wood")
	solid(c + Vector3(0, 7.6, -2.1), Vector3(4.4, 1.0, 0.12), steel, "wood")
	solid(c + Vector3(0, 10.2, 0), Vector3(5.0, 0.2, 5.0), Gfx.pbr("corrugated", 1.0, Color(0.3, 0.32, 0.3), 0.4, 0.8), "metal")
	for x in [-2.2, 2.2]:
		for z in [-2.2, 2.2]:
			solid(c + Vector3(x, 8.6, z), Vector3(0.12, 3.2, 0.12), steel, "wood", Vector3.ZERO, false)
	stairs(c + Vector3(2.1, 0, 2.4), Vector3(0, 0, -1), 35, 0.2, 0.28, 1.4, steel)
	lamp(c + Vector3(0, 9.6, 0), Color(1, 0.9, 0.7), 2.0, 8.0, false)


func trench(a: Vector3, b: Vector3) -> void:
	sandbags(a, rad_to_deg(atan2(b.x - a.x, b.z - a.z)) + 90.0, 3.4)
	sandbags(b, rad_to_deg(atan2(b.x - a.x, b.z - a.z)) + 90.0, 3.4)
	sandbags((a + b) * 0.5 + Vector3(2.0, 0, 0), 0.0, 2.6)


func build() -> void:
	var grass := Gfx.pbr("grass", 3.0, Color(0.62, 0.78, 0.5), 0.0, 0.95, 1.2)
	var dirt := Gfx.pbr("gravel", 3.0, Color(0.7, 0.62, 0.5), 0.0, 0.95, 1.4)
	var W := 55.0
	var L := 48.0
	ground(Vector3.ZERO, Vector2(W * 2, L * 2), grass, "dirt")
	# dirt road along the valley
	solid(Vector3(0, 0.02, 0), Vector3(7, 0.05, L * 2), dirt, "dirt", Vector3.ZERO, false)
	solid(Vector3(0, 0.03, -4), Vector3(W * 2, 0.05, 5), dirt, "dirt", Vector3.ZERO, false)
	# valley walls: rock cliffs
	var cliff := Gfx.pbr("gravel", 4.0, Color(0.5, 0.5, 0.48), 0.0, 0.95, 1.5)
	solid(Vector3(0, 6, -L - 1.5), Vector3(W * 2 + 6, 12, 3), cliff, "concrete")
	solid(Vector3(0, 6, L + 1.5), Vector3(W * 2 + 6, 12, 3), cliff, "concrete")
	solid(Vector3(-W - 1.5, 6, 0), Vector3(3, 12, L * 2), cliff, "concrete")
	solid(Vector3(W + 1.5, 6, 0), Vector3(3, 12, L * 2), cliff, "concrete")
	# buildings and structures
	cabin(Vector3(-38, 0, -24))
	cabin(Vector3(38, 0, 12))
	tower(Vector3(2, 0, -34))
	# bomb site platforms (marked with painted pads)
	for s in bomb_sites:
		solid(s + Vector3(0, 0.04, 0), Vector3(9, 0.08, 9), Gfx.pbr("concrete", 2.0, Color(0.36, 0.36, 0.34)), "concrete", Vector3.ZERO, false)
	# cover
	for p in [Vector3(-10, 0, -12), Vector3(10, 0, -16), Vector3(-6, 0, 8), Vector3(8, 0, 12), Vector3(-34, 0, 4), Vector3(36, 0, -6), Vector3(-26, 0, 22), Vector3(16, 0, -38)]:
		rock(p, rng.randf_range(1.6, 2.6), rng.randf_range(0, 180))
	trench(Vector3(-8, 0, 22), Vector3(8, 0, 22))
	trench(Vector3(-14, 0, -2), Vector3(14, 0, -2))
	trench(Vector3(-12, 0, -30), Vector3(10, 0, -30))
	for p in [Vector3(-3, 0, 14), Vector3(5, 0, 6), Vector3(-17, 0, -12)]:
		crate(p, 1.0, rng.randf_range(0, 90))
		crate(p + Vector3(1.1, 0, 0.2), 0.9, rng.randf_range(0, 90))
	for p in [Vector3(14, 0, -10), Vector3(-30, 0, -22), Vector3(34, 0, 26)]:
		barrel(p, Color(0.25, 0.4, 0.3))
		barrel(p + Vector3(0.7, 0, 0.3), Color(0.5, 0.2, 0.15))
	car(Vector3(-4, 0, -16), 70.0, Color(0.25, 0.3, 0.22))
	car(Vector3(30, 0, -14), -20.0, Color(0.3, 0.32, 0.25))
	fence(Vector3(-40, 0, 16), Vector3(-18, 0, 16))
	fence(Vector3(16, 0, 28), Vector3(40, 0, 28))
	jersey(Vector3(-2, 0, 30), 90.0)
	jersey(Vector3(3, 0, 30), 90.0)
	# forest
	var rr := RandomNumberGenerator.new()
	rr.seed = 77
	var placed := 0
	while placed < 70:
		var p := Vector3(rr.randf_range(-W + 3, W - 3), 0, rr.randf_range(-L + 3, L - 3))
		if absf(p.x) < 5.0:
			continue
		if p.distance_to(Vector3(-38, 0, -24)) < 9.0 or p.distance_to(Vector3(38, 0, 12)) < 9.0 or p.distance_to(Vector3(2, 0, -34)) < 7.0:
			continue
		var bad := false
		for s in bomb_sites:
			if p.distance_to(s) < 8.0:
				bad = true
		for sp in [Vector3(0, 0, 40), Vector3(0, 0, -40)]:
			if p.distance_to(sp) < 14.0:
				bad = true
		if bad:
			continue
		tree(p, rr.randf_range(7.0, 12.0))
		placed += 1
	dust_motes(Vector3(0, 3.0, 0), Vector3(W - 8, 3.0, L - 8), 160)
	spawn_points("BLUE", Vector3(0, 0, 41), Vector2(12, 2), 6, 0.0)
	spawn_points("RED", Vector3(0, 0, -42), Vector2(12, 2), 6, PI)
	for p in [Vector3(-18, 0, -8), Vector3(22, 0, -22), Vector3(0, 0, 0), Vector3(-20, 0, 12), Vector3(22, 0, 4), Vector3(-30, 0, -4), Vector3(30, 0, -4), Vector3(0, 0, 24), Vector3(0, 0, -22), Vector3(-12, 0, 30), Vector3(12, 0, -34)]:
		patrol.append(p)
	add_sky_env(Color(0.25, 0.5, 0.9), Color(0.75, 0.85, 0.95), Color(0.2, 0.25, 0.2), 1.7, Vector3(-52, -35, 0), Color(1.0, 0.95, 0.85), 1.1, 0.0015, Color(0.7, 0.8, 0.9), 1.0)
