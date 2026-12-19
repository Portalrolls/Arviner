extends Node3D

signal ammo_changed(current: int, reserve: int)
signal weapon_event(message: String)
signal weapon_changed(weapon_name: String)

const WEAPONS := [
	{"name": "CARBINE", "capacity": 30, "damage": 28.0, "interval": 0.105, "reserve": 120, "automatic": true},
	{"name": "SERVICE PISTOL", "capacity": 17, "damage": 42.0, "interval": 0.22, "reserve": 68, "automatic": false},
	{"name": "BREACH SHOTGUN", "capacity": 8, "damage": 15.0, "interval": 0.72, "reserve": 40, "automatic": false}
]

var slot := 0
var ammo := 30
var reserve_ammo := 120
var is_reloading := false
var is_inspecting := false
var can_fire := true
var recoil := 0.0
var camera: Camera3D
var weapon_root: Node3D
var magazine: MeshInstance3D
var slide: Node3D
var muzzle_flash: OmniLight3D
var _busy_tween: Tween

func _ready() -> void:
	_build_model()
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_changed.emit(WEAPONS[slot].name)

func _build_model() -> void:
	weapon_root = Node3D.new()
	weapon_root.name = "WeaponModel"
	add_child(weapon_root)
	_part(weapon_root, Vector3(0.0, 0.0, -0.16), Vector3(0.105, 0.12, 0.42), Color(0.075, 0.085, 0.09), 0.82)
	_part(weapon_root, Vector3(0.0, 0.025, -0.39), Vector3(0.045, 0.045, 0.32), Color(0.025, 0.03, 0.033), 0.92)
	_part(weapon_root, Vector3(0.0, 0.085, -0.13), Vector3(0.065, 0.045, 0.24), Color(0.13, 0.145, 0.15), 0.78)
	_part(weapon_root, Vector3(0.0, -0.105, -0.03), Vector3(0.075, 0.19, 0.105), Color(0.055, 0.06, 0.062), 0.35)
	_part(weapon_root, Vector3(0.0, -0.205, -0.16), Vector3(0.07, 0.16, 0.11), Color(0.045, 0.05, 0.052), 0.3)
	magazine = _part(weapon_root, Vector3(0.0, -0.17, -0.12), Vector3(0.07, 0.19, 0.095), Color(0.11, 0.12, 0.12), 0.48)
	slide = Node3D.new()
	slide.position = Vector3(0, 0.04, -0.18)
	weapon_root.add_child(slide)
	_part(slide, Vector3.ZERO, Vector3(0.08, 0.065, 0.28), Color(0.17, 0.18, 0.18), 0.88)
	muzzle_flash = OmniLight3D.new()
	muzzle_flash.light_color = Color(1.0, 0.68, 0.28)
	muzzle_flash.light_energy = 0.0
	muzzle_flash.omni_range = 2.8
	muzzle_flash.position = Vector3(0, 0.02, -0.55)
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

func fire() -> void:
	if is_reloading or is_inspecting or not can_fire:
		return
	if ammo <= 0:
		weapon_event.emit("EMPTY — RELOAD")
		return
	ammo -= 1
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_event.emit("FIRING")
	can_fire = false
	var profile: Dictionary = WEAPONS[slot]
	if camera:
		var origin := camera.global_position
		var direction := -camera.global_transform.basis.z
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 120.0)
		query.exclude = [get_parent().get_parent().get_rid()] if get_parent().get_parent() is CollisionObject3D else []
		var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
		if hit and hit.collider and hit.collider.has_method("take_damage"):
			var multiplier := 2.0 if hit.position.distance_to(origin) < 120.0 else 1.0
			hit.collider.take_damage(float(profile.damage) * multiplier)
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
	_busy_tween.parallel().tween_property(slide, "position:z", -0.145, 0.045)
	_busy_tween.tween_property(slide, "position:z", -0.18, 0.09)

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
	if index < 0 or index >= WEAPONS.size() or index == slot or is_reloading:
		return
	slot = index
	var profile: Dictionary = WEAPONS[slot]
	ammo = int(profile.capacity)
	reserve_ammo = int(profile.reserve)
	weapon_root.scale = Vector3(0.82, 0.82, 0.82)
	var tween := create_tween()
	tween.tween_property(weapon_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	ammo_changed.emit(ammo, reserve_ammo)
	weapon_changed.emit(str(profile.name))
	weapon_event.emit("WEAPON SELECTED")
