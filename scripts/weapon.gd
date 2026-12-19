extends Node3D

signal ammo_changed(current: int, reserve: int)
signal weapon_event(message: String)
signal weapon_changed(weapon_name: String)
signal hit_confirmed(headshot: bool, killed: bool)

const WEAPONS := [
	{"name": "CARBINE", "capacity": 30, "damage": 28.0, "interval": 0.105, "reserve": 120, "automatic": true, "body": Vector3(0.105, 0.12, 0.42), "barrel": 0.34},
	{"name": "SERVICE PISTOL", "capacity": 17, "damage": 42.0, "interval": 0.22, "reserve": 68, "automatic": false, "body": Vector3(0.09, 0.105, 0.25), "barrel": 0.16},
	{"name": "BREACH SHOTGUN", "capacity": 8, "damage": 15.0, "interval": 0.72, "reserve": 40, "automatic": false, "body": Vector3(0.14, 0.14, 0.56), "barrel": 0.48},
	{"name": "COMBAT KNIFE", "capacity": 0, "damage": 68.0, "interval": 0.52, "reserve": 0, "melee": true},
	{"name": "BARE HANDS", "capacity": 0, "damage": 24.0, "interval": 0.42, "reserve": 0, "melee": true}
]
var ammo_by_slot := [30, 17, 8, 0, 0]
var reserve_by_slot := [120, 68, 40, 0, 0]
var slot := 0
var ammo := 30
var reserve_ammo := 120
var is_reloading := false
var is_inspecting := false
var can_fire := true
var camera: Camera3D
var weapon_root: Node3D
var magazine: Node3D
var slide: Node3D
var muzzle_flash: OmniLight3D
var base_position := Vector3.ZERO
var motion_clock := 0.0
var _busy_tween: Tween

func _ready() -> void:
	weapon_root = Node3D.new()
	weapon_root.name = "WeaponModel"
	add_child(weapon_root)
	base_position = Vector3.ZERO
	_rebuild_model()
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_changed.emit(WEAPONS[slot].name)

func _part(parent: Node3D, pos: Vector3, size: Vector3, color: Color, metal: float, roughness: float = 0.34) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = roughness
	node.material_override = mat
	parent.add_child(node)
	return node

func _metal_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/weapon_surface.gdshader")
	mat.set_shader_parameter("base_color", Color(0.12, 0.14, 0.15, 1))
	mat.set_shader_parameter("brushed_metal", 0.86)
	mat.set_shader_parameter("surface_roughness", 0.22)
	return mat

func _rebuild_model() -> void:
	for child in weapon_root.get_children():
		weapon_root.remove_child(child)
		child.free()
	magazine = null
	slide = null
	muzzle_flash = null
	if slot == 3:
		_build_knife()
		return
	if slot == 4:
		_build_hands()
		return
	var profile: Dictionary = WEAPONS[slot]
	var body_size: Vector3 = profile.body
	var receiver := _part(weapon_root, Vector3(0, 0, -0.16), body_size, Color(0.075, 0.085, 0.09), 0.82)
	receiver.material_override = _metal_material()
	_part(weapon_root, Vector3(0, 0.025, -0.16 - float(profile.barrel) * 0.5), Vector3(0.045, 0.045, float(profile.barrel)), Color(0.025, 0.03, 0.033), 0.94, 0.2).material_override = _metal_material()
	_part(weapon_root, Vector3(0, body_size.y * 0.72, -0.13), Vector3(body_size.x * 0.62, 0.045, minf(body_size.z * 0.7, 0.3)), Color(0.13, 0.145, 0.15), 0.78)
	_part(weapon_root, Vector3(0, -0.105, -0.03), Vector3(0.075, 0.19, 0.105), Color(0.055, 0.06, 0.062), 0.12, 0.78)
	_part(weapon_root, Vector3(0, -0.205, -0.16), Vector3(0.07, 0.16, 0.11), Color(0.045, 0.05, 0.052), 0.08, 0.82)
	var rail := _part(weapon_root, Vector3(0, body_size.y * 0.9, -0.15), Vector3(0.035, 0.018, 0.27), Color(0.035, 0.04, 0.042), 0.82, 0.28)
	rail.material_override = _metal_material()
	_part(weapon_root, Vector3(0, body_size.y * 1.12, -0.14), Vector3(0.08, 0.045, 0.08), Color(0.04, 0.045, 0.048), 0.7, 0.26)
	var optic := _part(weapon_root, Vector3(0, body_size.y * 1.28, -0.16), Vector3(0.075, 0.065, 0.055), Color(0.04, 0.05, 0.05), 0.72, 0.2)
	var glass := ShaderMaterial.new()
	glass.shader = load("res://shaders/weapon_optic.gdshader")
	optic.material_override = glass
	magazine = Node3D.new()
	magazine.position = Vector3(0, -0.17, -0.12)
	weapon_root.add_child(magazine)
	var mag_height := 0.19 if slot == 0 else (0.13 if slot == 1 else 0.25)
	_part(magazine, Vector3.ZERO, Vector3(0.07, mag_height, 0.095), Color(0.11, 0.12, 0.12), 0.48, 0.55)
	_part(magazine, Vector3(0, mag_height * 0.52, -0.004), Vector3(0.028, 0.018, 0.045), Color(0.68, 0.43, 0.16), 0.78, 0.2)
	slide = Node3D.new()
	slide.position = Vector3(0, body_size.y * 0.35, -0.18)
	weapon_root.add_child(slide)
	var slide_mesh := _part(slide, Vector3.ZERO, Vector3(body_size.x * 0.76, 0.065, minf(body_size.z * 0.7, 0.32)), Color(0.17, 0.18, 0.18), 0.88, 0.2)
	slide_mesh.material_override = _metal_material()
	muzzle_flash = OmniLight3D.new()
	muzzle_flash.light_color = Color(1.0, 0.68, 0.28)
	muzzle_flash.light_energy = 0.0
	muzzle_flash.omni_range = 2.8
	muzzle_flash.position = Vector3(0, 0.02, -0.16 - float(profile.barrel))
	weapon_root.add_child(muzzle_flash)

func _build_knife() -> void:
	_part(weapon_root, Vector3(0, -0.06, -0.12), Vector3(0.055, 0.19, 0.065), Color(0.045, 0.05, 0.052), 0.12, 0.78)
	var blade := _part(weapon_root, Vector3(0, 0.02, -0.31), Vector3(0.035, 0.07, 0.31), Color(0.62, 0.67, 0.68), 0.96, 0.16)
	blade.material_override = _metal_material()
	_part(weapon_root, Vector3(0, -0.06, -0.2), Vector3(0.09, 0.025, 0.035), Color(0.12, 0.13, 0.13), 0.75, 0.25)

func _build_hands() -> void:
	for side in [-1.0, 1.0]:
		var hand := MeshInstance3D.new()
		var glove := CapsuleMesh.new()
		glove.radius = 0.07
		glove.height = 0.23
		hand.mesh = glove
		hand.position = Vector3(side * 0.105, -0.13, -0.18)
		hand.rotation.z = side * -0.3
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/viewmodel_glove.gdshader")
		hand.material_override = mat
		weapon_root.add_child(hand)

func set_camera(value: Camera3D) -> void:
	camera = value

func is_automatic() -> bool:
	return bool(WEAPONS[slot].get("automatic", false))

func fire() -> void:
	if is_reloading or is_inspecting or not can_fire:
		return
	var profile: Dictionary = WEAPONS[slot]
	if bool(profile.get("melee", false)):
		_melee_hit(float(profile.damage))
		_play_melee()
		weapon_event.emit("MELEE STRIKE")
		_set_cooldown(float(profile.interval))
		return
	if ammo <= 0:
		weapon_event.emit("EMPTY — RELOAD")
		return
	ammo -= 1
	ammo_by_slot[slot] = ammo
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_event.emit("FIRING")
	_set_cooldown(float(profile.interval))
	if camera:
		var pellet_count := 8 if slot == 2 else 1
		var pellet_damage := float(profile.damage) / float(pellet_count) if slot == 2 else float(profile.damage)
		var any_hit := false
		var any_headshot := false
		var any_kill := false
		for pellet in range(pellet_count):
			var origin := camera.global_position
			var direction := -camera.global_transform.basis.z
			if pellet_count > 1:
				direction = (direction + camera.global_transform.basis.x * randf_range(-0.035, 0.035) + camera.global_transform.basis.y * randf_range(-0.025, 0.025)).normalized()
			var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 120.0)
			var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
			if hit and hit.collider:
				var result: Variant = null
				if hit.collider.has_method("take_hit"):
					result = hit.collider.take_hit(pellet_damage, hit.position)
				elif hit.collider.has_method("take_damage"):
					hit.collider.take_damage(pellet_damage)
					result = {"headshot": false, "killed": false}
				if result is Dictionary:
					any_hit = true
					any_headshot = any_headshot or bool(result.get("headshot", false))
					any_kill = any_kill or bool(result.get("killed", false))
		if any_hit:
			hit_confirmed.emit(any_headshot, any_kill)
	_play_recoil()
	if muzzle_flash:
		muzzle_flash.light_energy = 3.5
		get_tree().create_tween().tween_property(muzzle_flash, "light_energy", 0.0, 0.055)

func _set_cooldown(seconds: float) -> void:
	can_fire = false
	get_tree().create_timer(seconds).timeout.connect(func(): can_fire = true)

func _melee_hit(damage: float) -> void:
	if not camera:
		return
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 1.8)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider:
		var result: Variant = null
		if hit.collider.has_method("take_hit"):
			result = hit.collider.take_hit(damage, hit.position)
		elif hit.collider.has_method("take_damage"):
			hit.collider.take_damage(damage)
		if result is Dictionary:
			hit_confirmed.emit(bool(result.get("headshot", false)), bool(result.get("killed", false)))

func _play_melee() -> void:
	if _busy_tween and _busy_tween.is_running():
		_busy_tween.kill()
	_busy_tween = create_tween()
	_busy_tween.tween_property(weapon_root, "position", Vector3(-0.14, -0.13, -0.22), 0.09)
	_busy_tween.tween_property(weapon_root, "position", Vector3(0.04, 0.02, 0.08), 0.08)
	_busy_tween.tween_property(weapon_root, "position", Vector3.ZERO, 0.19)

func _play_recoil() -> void:
	if _busy_tween and _busy_tween.is_running():
		_busy_tween.kill()
	_busy_tween = create_tween()
	_busy_tween.tween_property(weapon_root, "position", Vector3(0, -0.035, 0.11), 0.045)
	_busy_tween.tween_property(weapon_root, "position", Vector3.ZERO, 0.16)
	if slide:
		var slide_rest_z := slide.position.z
		_busy_tween.parallel().tween_property(slide, "position:z", slide_rest_z + 0.035, 0.045)
		_busy_tween.tween_property(slide, "position:z", slide_rest_z, 0.09)

func set_motion(speed: float, sprinting: bool, delta: float) -> void:
	var intensity := clampf(speed / 5.0, 0.0, 1.0)
	motion_clock += delta * (13.0 if sprinting else 8.0)
	var bob := sin(motion_clock) * (0.014 if sprinting else 0.007) * intensity
	var sway := cos(motion_clock * 0.5) * 0.012 * intensity
	var target := base_position + Vector3(sway, bob, 0)
	weapon_root.position = weapon_root.position.lerp(target, delta * 9.0)

func reload() -> void:
	if is_reloading or is_inspecting or magazine == null or ammo >= int(WEAPONS[slot].capacity) or reserve_ammo <= 0:
		return
	is_reloading = true
	weapon_event.emit("RELOADING")
	var tween := create_tween()
	tween.tween_property(magazine, "position:y", -0.38, 0.24).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.3)
	tween.tween_property(magazine, "position:y", -0.17, 0.28).set_trans(Tween.TRANS_BACK)
	tween.tween_callback(_finish_reload)

func _finish_reload() -> void:
	var capacity := int(WEAPONS[slot].capacity)
	var loaded := mini(capacity - ammo, reserve_ammo)
	ammo += loaded
	reserve_ammo -= loaded
	ammo_by_slot[slot] = ammo
	reserve_by_slot[slot] = reserve_ammo
	is_reloading = false
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_event.emit("READY")

func inspect() -> void:
	if is_reloading or is_inspecting:
		return
	is_inspecting = true
	weapon_event.emit("WEAPON CHECK")
	var tween := create_tween()
	tween.tween_property(weapon_root, "rotation:z", deg_to_rad(-22), 0.28)
	tween.parallel().tween_property(weapon_root, "position", Vector3(-0.12, -0.04, 0.02), 0.28)
	tween.tween_interval(0.65)
	tween.tween_property(weapon_root, "rotation:z", 0.0, 0.3)
	tween.parallel().tween_property(weapon_root, "position", base_position, 0.3)
	tween.tween_callback(func():
		is_inspecting = false
		weapon_event.emit("READY")
	)

func play_medical_animation() -> void:
	if _busy_tween and _busy_tween.is_running():
		_busy_tween.kill()
	_busy_tween = create_tween()
	_busy_tween.tween_property(weapon_root, "position", Vector3(-0.24, -0.22, -0.08), 0.22)
	_busy_tween.tween_interval(0.7)
	_busy_tween.tween_property(weapon_root, "position", base_position, 0.28)

func select_slot(index: int) -> void:
	if index < 0 or index >= WEAPONS.size() or index == slot or is_reloading or is_inspecting:
		return
	ammo_by_slot[slot] = ammo
	reserve_by_slot[slot] = reserve_ammo
	slot = index
	ammo = ammo_by_slot[slot]
	reserve_ammo = reserve_by_slot[slot]
	_rebuild_model()
	weapon_root.scale = Vector3(0.82, 0.82, 0.82)
	var tween := create_tween()
	tween.tween_property(weapon_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_changed.emit(str(WEAPONS[slot].name))
	weapon_event.emit("WEAPON SELECTED")
