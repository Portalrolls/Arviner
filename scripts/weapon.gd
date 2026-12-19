extends Node3D

signal ammo_changed(current: int, reserve: int)
signal weapon_event(message: String)
signal weapon_changed(weapon_name: String)

const WEAPONS := [
	{"name": "CARBINE", "capacity": 30, "damage": 28.0, "interval": 0.105, "reserve": 120, "automatic": true, "body": Vector3(0.105, 0.12, 0.42), "barrel": 0.34},
	{"name": "SERVICE PISTOL", "capacity": 17, "damage": 42.0, "interval": 0.22, "reserve": 68, "automatic": false, "body": Vector3(0.09, 0.105, 0.25), "barrel": 0.16},
	{"name": "BREACH SHOTGUN", "capacity": 8, "damage": 15.0, "interval": 0.72, "reserve": 40, "automatic": false, "body": Vector3(0.14, 0.14, 0.56), "barrel": 0.48}
]
var ammo_by_slot := [30, 17, 8]
var reserve_by_slot := [120, 68, 40]
var slot := 0
var ammo := 30
var reserve_ammo := 120
var is_reloading := false
var is_inspecting := false
var can_fire := true
var camera: Camera3D
var weapon_root: Node3D
var magazine: MeshInstance3D
var slide: Node3D
var muzzle_flash: OmniLight3D
var _busy_tween: Tween

func _ready() -> void:
	weapon_root = Node3D.new()
	weapon_root.name = "WeaponModel"
	add_child(weapon_root)
	_rebuild_model()
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_changed.emit(WEAPONS[slot].name)

func _rebuild_model() -> void:
	for child in weapon_root.get_children():
		weapon_root.remove_child(child)
		child.free()
	var profile: Dictionary = WEAPONS[slot]
	var body_size: Vector3 = profile.body
	_part(weapon_root, Vector3(0, 0, -0.16), body_size, Color(0.075, 0.085, 0.09), 0.82)
	_part(weapon_root, Vector3(0, 0.025, -0.16 - float(profile.barrel) * 0.5), Vector3(0.045, 0.045, float(profile.barrel)), Color(0.025, 0.03, 0.033), 0.92)
	_part(weapon_root, Vector3(0, body_size.y * 0.72, -0.13), Vector3(body_size.x * 0.62, 0.045, minf(body_size.z * 0.7, 0.3)), Color(0.13, 0.145, 0.15), 0.78)
	_part(weapon_root, Vector3(0, -0.105, -0.03), Vector3(0.075, 0.19, 0.105), Color(0.055, 0.06, 0.062), 0.35)
	_part(weapon_root, Vector3(0, -0.205, -0.16), Vector3(0.07, 0.16, 0.11), Color(0.045, 0.05, 0.052), 0.3)
	var mag_height := 0.19 if slot == 0 else (0.13 if slot == 1 else 0.25)
	magazine = _part(weapon_root, Vector3(0, -0.17, -0.12), Vector3(0.07, mag_height, 0.095), Color(0.11, 0.12, 0.12), 0.48)
	slide = Node3D.new()
	slide.position = Vector3(0, body_size.y * 0.35, -0.18)
	weapon_root.add_child(slide)
	_part(slide, Vector3.ZERO, Vector3(body_size.x * 0.76, 0.065, minf(body_size.z * 0.7, 0.32)), Color(0.17, 0.18, 0.18), 0.88)
	muzzle_flash = OmniLight3D.new()
	muzzle_flash.light_color = Color(1.0, 0.68, 0.28)
	muzzle_flash.light_energy = 0.0
	muzzle_flash.omni_range = 2.8
	muzzle_flash.position = Vector3(0, 0.02, -0.16 - float(profile.barrel))
	weapon_root.add_child(muzzle_flash)

func _part(parent: Node3D, pos: Vector3, size: Vector3, color: Color, metal: float) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = 0.34
	node.material_override = mat
	parent.add_child(node)
	return node

func set_camera(value: Camera3D) -> void:
	camera = value

func is_automatic() -> bool:
	return bool(WEAPONS[slot].automatic)

func fire() -> void:
	if is_reloading or is_inspecting or not can_fire:
		return
	if ammo <= 0:
		weapon_event.emit("EMPTY — RELOAD")
		return
	ammo -= 1
	ammo_by_slot[slot] = ammo
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_event.emit("FIRING")
	can_fire = false
	var profile: Dictionary = WEAPONS[slot]
	if camera:
		var origin := camera.global_position
		var direction := -camera.global_transform.basis.z
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 120.0)
		var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
		if hit and hit.collider and hit.collider.has_method("take_damage"):
			hit.collider.take_damage(float(profile.damage))
	_play_recoil()
	var timer := get_tree().create_timer(float(profile.interval))
	timer.timeout.connect(func(): can_fire = true)
	muzzle_flash.light_energy = 3.5
	get_tree().create_tween().tween_property(muzzle_flash, "light_energy", 0.0, 0.055)

func _play_recoil() -> void:
	if _busy_tween and _busy_tween.is_running():
		_busy_tween.kill()
	_busy_tween = create_tween()
	_busy_tween.tween_property(weapon_root, "position", Vector3(0, -0.035, 0.11), 0.045)
	_busy_tween.tween_property(weapon_root, "position", Vector3.ZERO, 0.16)
	var slide_rest_z := slide.position.z
	_busy_tween.parallel().tween_property(slide, "position:z", slide_rest_z + 0.035, 0.045)
	_busy_tween.tween_property(slide, "position:z", slide_rest_z, 0.09)

func reload() -> void:
	if is_reloading or is_inspecting or ammo >= int(WEAPONS[slot].capacity) or reserve_ammo <= 0:
		return
	is_reloading = true
	weapon_event.emit("RELOADING")
	var tween := create_tween()
	tween.tween_property(magazine, "position:y", -0.34, 0.25).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.38)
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
	tween.parallel().tween_property(weapon_root, "position", Vector3.ZERO, 0.3)
	tween.tween_callback(func():
		is_inspecting = false
		weapon_event.emit("READY")
	)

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
