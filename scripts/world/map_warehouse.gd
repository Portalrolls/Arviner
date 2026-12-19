class_name MapWarehouse
extends MapBase
## WAREHOUSE: dim storage hall with shelving rows, catwalk, flickering lights, dust shafts.


func _init() -> void:
	super()
	map_name = "WAREHOUSE"
	map_size = Vector2(60, 44)


func build() -> void:
	var W := 30.0
	var L := 22.0
	var H := 10.0
	var floor_m := Gfx.pbr("concrete", 3.0, Color(0.62, 0.62, 0.6), 0.0, 0.75, 1.2)
	var wall_m := Gfx.pbr("corrugated", 1.5, Color(0.55, 0.58, 0.55), 0.5, 0.8)
	var brick := Gfx.pbr("brick", 2.0, Color(0.85, 0.7, 0.62))
	var steel := Gfx.pbr("metal_plate", 1.0, Color(0.45, 0.5, 0.55), 0.8, 0.6)
	var diamond := Gfx.pbr("diamond_plate", 1.0, Color(0.7, 0.72, 0.75), 0.8, 0.6)
	ground(Vector3.ZERO, Vector2(W * 2, L * 2), floor_m, "concrete")
	solid(Vector3(0, H + 0.2, 0), Vector3(W * 2 + 2, 0.4, L * 2 + 2), steel, "metal")
	wall(Vector2(-W, -L), Vector2(W, -L), H, 0.6, brick, [[27.0, 31.0, 0.0, 4.2]])
	wall(Vector2(W, -L), Vector2(W, L), H, 0.6, wall_m)
	wall(Vector2(W, L), Vector2(-W, L), H, 0.6, brick, [[25.0, 29.0, 0.0, 4.2]])
	wall(Vector2(-W, L), Vector2(-W, -L), H, 0.6, wall_m)
	# high windows on long walls
	for x in range(-24, 25, 8):
		lamp(Vector3(x, H - 3.0, -L + 0.5), Color(0.7, 0.8, 1.0), 2.0, 9.0, false, false, false)
		glass_panel(Vector3(x, H - 2.2, -L + 0.28), Vector2(3.0, 1.2))
	# shelving rows
	for row in 4:
		var z := -14.0 + row * 8.0 if row < 4 else 0.0
		var x0 := -20.0
		while x0 < 20.0:
			if not (absf(x0) < 3.0):
				shelf(Vector3(x0 + 1.5, 0, z), 3.0, 0.0, 4, true)
			x0 += 3.2
	# central loading zone
	for p in [Vector3(-2, 0, -4), Vector3(4, 0, 2), Vector3(-5, 0, 6), Vector3(1, 0, -9)]:
		pallet(p, rng.randf_range(-20, 20), rng.randi_range(1, 3))
	var has_real_crate := ResourceLoader.exists("res://assets/models/polyhaven/old_military_crate/model.gltf")
	crate(Vector3(0, 0, 0), 1.4, 12, 0)
	crate(Vector3(1.6, 0, 0.4), 1.0, -10, 1)
	crate(Vector3(0.6, 0.54 if has_real_crate else 1.4, 0.1), 1.0, 30, 0)
	container(Vector3(24, 0, 12), 90.0, Color(0.2, 0.35, 0.5), 1)
	container(Vector3(-24, 0, -4), 90.0, Color(0.6, 0.45, 0.12), 1)
	# catwalk with stairs
	solid(Vector3(-26, 4.2, 0), Vector3(3.0, 0.2, 40), diamond, "metal")
	for z in range(-19, 20, 4):
		solid(Vector3(-27.4, 4.9, z), Vector3(0.06, 1.2, 0.06), steel, "metal", Vector3.ZERO, false)
	solid(Vector3(-27.4, 5.3, 0), Vector3(0.06, 0.06, 40), steel, "metal", Vector3.ZERO, false)
	solid(Vector3(-24.6, 5.3, 0), Vector3(0.06, 0.06, 40), steel, "metal", Vector3.ZERO, false)
	stairs(Vector3(-24.5, 0, 18), Vector3(0, 0, -1), 21, 0.2, 0.34, 2.2, diamond)
	stairs(Vector3(-24.5, 0, -18), Vector3(0, 0, 1), 21, 0.2, 0.34, 2.2, diamond)
	# Real industrial cart replaces the old placeholder loading block.
	var cart := imported_prop("industrial_storage_cart", Vector3(10, 0, -3), Vector3(1.55, 1.4, 1.05), "metal", 25.0)
	if cart == null:
		solid(Vector3(10, 0.7, -3), Vector3(1.2, 1.4, 2.2), Gfx.pbr("metal_plate", 1.0, Color(0.9, 0.7, 0.1), 0.6, 0.7), "metal", Vector3(0, 25, 0))
		solid(Vector3(10.8, 1.6, -4.2), Vector3(0.1, 3.2, 0.1), steel, "metal", Vector3(0, 25, 0))

	# Utility equipment and surveillance make the warehouse feel occupied.
	generator_prop(Vector3(-14, 0, 14), -25.0)
	flood_light(Vector3(-10, 0, 12), 20.0)
	flood_light(Vector3(10, 0, -12), 200.0)
	security_camera(Vector3(-29.5, 8.0, 0), 90.0)
	security_camera(Vector3(29.5, 8.0, 0), -90.0)
	imported_visual("old_gas_mask", Vector3(16, 1.8, 21.5), Vector3.ONE * 0.8)
	# lights: sparse, some flicker
	var i := 0
	for z in [-14.0, -6.0, 2.0, 10.0, 16.0]:
		for x in [-18.0, -6.0, 6.0, 18.0]:
			i += 1
			lamp(Vector3(x, H - 1.2, z), Color(1.0, 0.85, 0.62), 7.0, 15.0, false, i % 4 == 0, true, true)
	# light shafts (spot)
	for x in [-10.0, 12.0]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(x, H - 0.5, -L + 1.0)
		sp.rotation_degrees = Vector3(-60, 0, 0)
		sp.spot_range = 40.0
		sp.spot_angle = 22.0
		sp.light_energy = 8.0
		sp.light_color = Color(0.8, 0.9, 1.0)
		sp.shadow_enabled = true
		add_child(sp)
	fan(Vector3(-12, H - 2.0, 0), 1.6, 2.2)
	fan(Vector3(12, H - 2.0, 0), 1.6, 1.8)
	fan(Vector3(0, H - 2.0, -12), 1.6, 2.6)
	for z in range(-16, 17, 8):
		pipe_run(Vector3(-W + 1, H - 1.0, z), Vector3(W - 1, H - 1.0, z), 0.14, Color(0.6, 0.35, 0.2))
	hanging_cable(Vector3(-8, H - 0.5, 10), Vector3(8, H - 0.5, 11), 1.2)
	hanging_cable(Vector3(-20, H - 0.5, -8), Vector3(-6, H - 0.5, -8), 0.9)
	banner(Vector3(10, H - 1.0, 18), Vector2(2.2, 3.0), Color(0.15, 0.25, 0.4))
	steam_vent(Vector3(26, 0.05, -16))
	steam_vent(Vector3(-14, 0.05, 20))
	dust_motes(Vector3(0, 4.5, 0), Vector3(W - 3, 4.5, L - 2), 420)
	puddle(Vector3(-6, 0, 4), Vector2(3.4, 2.2), 20)
	puddle(Vector3(14, 0, -10), Vector2(2.6, 1.8), -15)
	# spawns
	spawn_points("BLUE", Vector3(0, 0, 18.5), Vector2(14, 2), 6, 0.0)
	spawn_points("RED", Vector3(0, 0, -18.5), Vector2(14, 2), 6, PI)
	for p in [Vector3(-16, 0, -10), Vector3(16, 0, -10), Vector3(-16, 0, 10), Vector3(16, 0, 10), Vector3(0, 0, -2), Vector3(-22, 0, 14), Vector3(22, 0, -14), Vector3(0, 0, 14), Vector3(0, 0, -14)]:
		patrol.append(p)
	add_sky_env(Color(0.12, 0.14, 0.18), Color(0.25, 0.28, 0.32), Color(0.06, 0.06, 0.07), 0.0, Vector3.ZERO, Color.WHITE, 1.0, 0.012, Color(0.45, 0.5, 0.55), 1.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.8)
	env.ambient_light_energy = 1.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.85, 0.88, 0.95)
