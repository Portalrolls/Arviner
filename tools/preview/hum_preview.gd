extends Node3D
func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-45, -30, 0)
	add_child(l)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	fl.mesh = pm
	fl.material_override = Gfx.pbr("concrete", 2.0)
	add_child(fl)
	var h := Humanoid.new()
	add_child(h)
	h.build(Color(0.8, 0.2, 0.2), 0)
	h.equip("carbine")
	var args := OS.get_cmdline_user_args()
	var xr := "xray" in args
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(2.0, 1.3, -1.2)
	cam.look_at(Vector3(0, 0.95, 0))
	if "front" in args:
		cam.position = Vector3(0.6, 1.3, -2.6)
		cam.look_at(Vector3(0, 1.0, 0))
	await get_tree().create_timer(0.5).timeout
	if xr:
		h.show_xray("R_ARM", 5.0)
		await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/hum.png")
	get_tree().quit()
