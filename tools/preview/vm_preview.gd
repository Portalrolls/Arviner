extends Node3D
## Dev tool: renders the viewmodel to /tmp/vm_*.png. Run with xvfb + --rendering-driver opengl3.
var vm: ViewModel
func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.3, 0.45, 0.7)
	psm.sky_horizon_color = Color(0.75, 0.8, 0.85)
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-50, -30, 0)
	add_child(l)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor_m.mesh = pm
	floor_m.material_override = Gfx.pbr("concrete", 2.0, Color.WHITE, 0, 1, 1, true)
	add_child(floor_m)
	var cam := Camera3D.new()
	cam.fov = 88
	cam.near = 0.02
	cam.position = Vector3(0, 1.6, 0)
	add_child(cam)
	vm = ViewModel.new()
	vm.setup(cam)
	var args := OS.get_cmdline_user_args()
	var slot := 0
	var ads := 0.0
	var anim := ""
	var view := ""
	for a in args:
		if a.begins_with("slot="): slot = int(a.substr(5))
		if a.begins_with("ads="): ads = float(a.substr(4))
		if a.begins_with("anim="): anim = a.substr(5)
		if a.begins_with("view="): view = a.substr(5)
	await vm.equip(slot, true)
	vm.aim_t = ads
	await get_tree().create_timer(0.3).timeout
	var t := 0.0
	match anim:
		"reload": vm.play_reload(true, func(a): pass); t = 0.9
		"bandage_l": vm.play_bandage("L_ARM", func(): pass, func(): pass); t = 2.2
		"bandage_leg": vm.play_bandage("L_LEG", func(): pass, func(): pass); t = 2.4
		"melee": vm.play_melee(func(): pass); t = 0.16
		"grenade": vm.play_grenade(func(): pass, func(): pass); t = 0.9
		"xray": vm.xray_arm(true, 2.0); t = 0.6
	if t > 0: await get_tree().create_timer(t).timeout
	var views: PackedStringArray = view.split(",") if view != "" else PackedStringArray(["hip"])
	var dist := 0.9
	var cen := Vector3(0, 0, -0.1)
	for a in args:
		if a.begins_with("dist="): dist = float(a.substr(5))
		if a.begins_with("c="):
			var pp := a.substr(2).split(",")
			cen = Vector3(float(pp[0]), float(pp[1]), float(pp[2]))
	for vw in views:
		if vw == "hip":
			cam.current = true
		else:
			var c2 := Camera3D.new()
			add_child(c2)
			var center: Vector3 = vm.holder.global_position + cam.global_transform.basis * cen
			var off := Vector3(dist, 0.1, 0.0)
			if vw == "top": off = Vector3(0.0, dist, 0.05)
			if vw == "front": off = Vector3(0.0, 0.1, -dist)
			if vw == "back": off = Vector3(0.0, 0.1, dist)
			if vw == "left": off = Vector3(-dist, 0.1, 0.0)
			c2.fov = 50
			c2.global_position = center + cam.global_transform.basis * off
			c2.look_at(center, Vector3.UP if vw != "top" else Vector3(0, 0, -1))
			c2.current = true
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/vm_%d_%s_%s.png" % [slot, anim if anim != "" else ("ads" if ads > 0.5 else "pose"), vw])
	get_tree().quit()
