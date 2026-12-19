class_name WeaponSystem
extends Node
## Player-side weapon logic: ammo, fire modes, hitscan, recoil, reload, melee, grenades.

signal changed
signal hit_marker(zone: String, kill: bool)
signal fired

var player: Node
var vm: ViewModel
var cam: Camera3D
var slot := 0
var mags := [0, 0, 0, 0, 0]
var reserves := [0, 0, 0, 0, 0]
var mode_idx := [0, 0, 0, 0, 0]
var grenades := 3 + (2 if SessionState.has_gear("frag") else 0)
var infinite_ammo := false
var reloading := false
var busy := false           # grenade / bandage / inspect
var bloom := 0.0
var _next_fire := 0.0
var _flash: Node3D
var _shots := 0
var _held_trigger := false
var _switch_lock := 0.0
var def: Dictionary = {}
var enabled := true
var no_cd := false          # admin option: no fire delay, instant reload, endless grenades


func setup(p: Node, viewmodel: ViewModel, camera: Camera3D) -> void:
	player = p
	vm = viewmodel
	cam = camera
	refill()
	select(0, true)


func refill() -> void:
	for i in WeaponDefs.DEFS.size():
		mags[i] = WeaponDefs.DEFS[i].mag
		reserves[i] = WeaponDefs.DEFS[i].reserve
	grenades = 3 + (2 if SessionState.has_gear("frag") else 0)
	changed.emit()


func current_mode() -> String:
	var m: Array = def.get("modes", [])
	if m.is_empty():
		return ""
	return m[mode_idx[slot] % m.size()]


func select(s: int, instant: bool = false) -> void:
	if s < 0 or s >= WeaponDefs.DEFS.size():
		return
	if not instant and (s == slot or _switch_lock > 0.0):
		return
	slot = s
	def = WeaponDefs.get_def(s)
	reloading = false
	_switch_lock = 0.35
	vm.cancel()
	vm.equip(s, instant)
	_attach_flash()
	if def.type == "gun" and mags[slot] <= 0:
		vm.set_slide_locked(true)
	changed.emit()


func _attach_flash() -> void:
	_flash = null
	if def.type != "gun":
		return
	var mz := vm.get_marker("Muzzle")
	if mz:
		_flash = FX.build_flash_node(def.flash)
		_flash.scale = Vector3.ONE
		mz.add_child(_flash)
		Gfx.set_layers_recursive(_flash, 1)


func _process(delta: float) -> void:
	_switch_lock = maxf(0.0, _switch_lock - delta)
	bloom = maxf(0.0, bloom - delta * 2.4)
	if not enabled or player == null or not player.alive:
		return
	if player.input_blocked():
		return
	for i in 5:
		if Input.is_action_just_pressed("slot_%d" % (i + 1)) and not busy:
			select(i)
	if Input.is_action_just_pressed("next_weapon") and not busy:
		select((slot + 1) % 5)
	if Input.is_action_just_pressed("prev_weapon") and not busy:
		select((slot + 4) % 5)
	if busy:
		return
	if Input.is_action_just_pressed("reload"):
		reload()
	if Input.is_action_just_pressed("fire_mode") and def.type == "gun":
		mode_idx[slot] += 1
		Sfx.play_ui("ui_click", -10.0)
		changed.emit()
	if Input.is_action_just_pressed("inspect") and not reloading:
		vm.play_inspect()
	if Input.is_action_just_pressed("throw_grenade"):
		throw_grenade()
	if Input.is_action_just_pressed("melee") and def.type == "gun":
		quick_melee()
	var press := Input.is_action_pressed("fire")
	var just := Input.is_action_just_pressed("fire")
	if def.type == "melee":
		if just or (press and Time.get_ticks_msec() * 0.001 >= _next_fire and slot == 4):
			melee_attack()
	else:
		var auto := current_mode() == "AUTO"
		if (auto and press) or just:
			fire()


func fire() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now < _next_fire or vm.busy and not reloading or _switch_lock > 0.1:
		return
	if player.sprint_blocked():
		return
	if reloading:
		if def.get("shell_reload", false) and mags[slot] > 0:
			reloading = false
			vm.cancel()
			vm.equip(slot, true)
			_attach_flash()
		else:
			return
	if mags[slot] <= 0:
		_next_fire = now + 0.25
		Sfx.play_ui("empty_click", -4.0)
		if reserves[slot] > 0 or infinite_ammo:
			reload()
		return
	_next_fire = now if no_cd else now + def.interval
	if not infinite_ammo:
		mags[slot] -= 1
	_shots += 1
	var ads: float = player.ads_t
	var spread: float = lerpf(def.spread_hip, def.spread_ads, ads)
	spread *= 1.0 + clampf(player.speed_h / 4.5, 0.0, 1.2) * lerpf(0.9, 0.3, ads)
	spread *= 1.0 + bloom
	if player.crouch_t > 0.5:
		spread *= 0.75
	if not player.is_on_floor():
		spread *= 2.2
	spread *= 1.0 + player.arm_penalty() * 0.45
	bloom = minf(bloom + 0.12 if def.id != "shotgun" else bloom, 1.2)
	var origin: Vector3 = cam.global_position
	var world: World3D = cam.get_world_3d()
	var ex := Combat.exclusions(player)
	var muzzle := vm.get_marker("Muzzle")
	var mpos: Vector3 = muzzle.global_position if muzzle else origin
	var killed := false
	var any := false
	var zone_hit := ""
	for i in def.pellets:
		var dir := Combat.spread_dir(cam.global_transform.basis, spread)
		var res := Combat.ballistic_ray(world, origin, dir, float(def.get("bullet_speed", 760.0)), def.range, ex)
		var endp: Vector3 = res.position if res.has("position") else origin + dir * def.range
		if res.get("hit", false):
			var actor = res.get("actor")
			var alive_before: bool = actor != null and is_instance_valid(actor) and actor.get("alive") == true
			var dmg: float = def.damage
			# damage falls off with distance: full up to 35 percent of range, down to 55 percent at max range
			var fall := clampf((origin.distance_to(endp) - def.range * 0.35) / (def.range * 0.65), 0.0, 1.0)
			dmg *= lerpf(1.0, 0.55, fall)
			var impact_dir: Vector3 = res.get("direction", dir)
			if Combat.apply(res, dmg, impact_dir, player, def.id):
				any = true
				zone_hit = res.zone
				if alive_before and actor.get("alive") == false:
					killed = true
		if def.pellets == 1 and _shots % 2 == 0 or def.pellets > 1 and i < 3:
			FX.tracer(mpos, endp, 0.01)
	if any:
		hit_marker.emit(zone_hit, killed)
		Sfx.play_ui("headshot_tick" if zone_hit == "HEAD" else "hit_tick", -4.0)
	# presentation
	Sfx.play_ui(def.sound, -2.0)
	vm.fire_kick(def.kick, def.recoil_pitch)
	FX.fire_flash(_flash)
	if muzzle:
		FX.muzzle_smoke(muzzle.global_position, -muzzle.global_transform.basis.z, def.flash)
	var ej := vm.get_marker("Eject")
	if def.get("eject", false) and ej:
		FX.eject_casing(ej.global_position, ej.global_transform.basis)
	elif def.id == "shotgun":
		vm.play_pump()
		get_tree().create_timer(0.3).timeout.connect(func():
			var e := vm.get_marker("Eject")
			if e: FX.eject_casing(e.global_position, e.global_transform.basis, true))
		_next_fire = now if no_cd else now + def.interval
	var pk: float = 0.5 if ads > 0.5 else 1.0
	player.add_recoil(def.recoil_pitch * pk * (0.85 + randf() * 0.3), randf_range(-def.recoil_yaw, def.recoil_yaw) * pk)
	Combat.noise(get_tree(), player.global_position, 55.0, player)
	if mags[slot] <= 0:
		vm.set_slide_locked(true)
	fired.emit()
	changed.emit()


func reload() -> void:
	if reloading or busy or def.type != "gun" or _switch_lock > 0.1:
		return
	var cap: int = def.mag
	if mags[slot] >= cap + (0 if def.id == "shotgun" else 1) and not infinite_ammo:
		return
	if mags[slot] >= cap:
		return
	if reserves[slot] <= 0 and not infinite_ammo:
		return
	if no_cd:
		mags[slot] = cap
		Sfx.play_ui("ui_click", -8.0)
		changed.emit()
		return
	reloading = true
	var g := slot
	if def.id == "shotgun":
		_shell_step(g)
		return
	var empty: bool = mags[slot] <= 0
	vm.play_reload(empty, func(_ok):
		if g != slot or not reloading:
			return
		var capn: int = cap + (0 if empty else 1)
		var need: int = capn - mags[slot]
		var take: int = need if infinite_ammo else mini(need, reserves[slot])
		mags[slot] += take
		if not infinite_ammo:
			reserves[slot] -= take
		reloading = false
		changed.emit())


func _shell_step(g: int) -> void:
	if g != slot or not reloading:
		return
	vm.play_reload(false, func(_ok):
		if g != slot or not reloading:
			return
		mags[slot] += 1
		if not infinite_ammo:
			reserves[slot] -= 1
		changed.emit()
		if mags[slot] < def.mag and (reserves[slot] > 0 or infinite_ammo):
			_shell_step(g)
		else:
			reloading = false
			vm.play_pump())


func melee_attack() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now < _next_fire or vm.busy:
		return
	_next_fire = now if no_cd else now + def.interval
	vm.play_melee(_melee_hit)


func _melee_hit() -> void:
	var origin: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_transform.basis.z
	var world: World3D = cam.get_world_3d()
	var res := Combat.ray(world, origin, origin + dir * def.range, Combat.exclusions(player))
	if not res.get("hit", false):
		# wider cone check for forgiving hits
		for off in [Vector3(0.25, 0, 0), Vector3(-0.25, 0, 0), Vector3(0, -0.3, 0)]:
			var d2: Vector3 = (dir * def.range + cam.global_transform.basis * off).normalized()
			res = Combat.ray(world, origin, origin + d2 * def.range, Combat.exclusions(player))
			if res.get("hit", false):
				break
	if not res.get("hit", false):
		return
	var actor = res.get("actor")
	var dmg: float = def.damage
	if actor and is_instance_valid(actor):
		var fwd := Vector3.FORWARD
		if actor is Node3D:
			fwd = -(actor as Node3D).global_transform.basis.z
		if fwd.dot(dir) > 0.45 and def.has("back_damage"):
			dmg = def.back_damage
		var was_alive: bool = actor.get("alive") == true
		Combat.apply(res, dmg / Combat.ZONE_MULT.get(res.zone, 1.0) if dmg >= 100.0 else dmg, dir, player, def.id)
		Sfx.play_ui("stab" if def.id == "knife" else "punch", -2.0)
		hit_marker.emit(res.zone, was_alive and actor.get("alive") == false)
		player.add_recoil(0.4, randf_range(-0.3, 0.3))
	else:
		Sfx.play_at("impact_metal" if def.id == "knife" else "punch", res.position, -6.0)
		FX.impact(res.position, res.normal, res.collider, false)
		if def.id == "knife":
			Sfx.play_ui("stab", -10.0)


func quick_melee() -> void:
	if busy or slot >= 3:
		return
	var prev := slot
	busy = true
	select(3)
	await get_tree().create_timer(0.38).timeout
	melee_attack()
	await get_tree().create_timer(0.55).timeout
	busy = false
	select(prev)


func throw_grenade() -> void:
	if busy or grenades <= 0 or vm.busy:
		return
	busy = true
	reloading = false
	if not no_cd:
		grenades -= 1
	changed.emit()
	vm.play_grenade(func():
		var fwd: Vector3 = -cam.global_transform.basis.z
		var pos: Vector3 = cam.global_position + fwd * 0.5 + Vector3(0.12, -0.12, 0)
		Grenade.spawn(get_tree().current_scene, pos, fwd * 15.0 + Vector3.UP * 3.2 + player.velocity * 0.6, player)
		Sfx.play_ui("swish", -3.0),
		func():
			busy = false
			changed.emit())


func add_ammo_all() -> void:
	refill()


## Admin/test helper: puts a shop weapon into its slot with full ammo and takes it in hand.
func give(item_id: String) -> bool:
	var s := WeaponDefs.set_item(item_id)
	if s < 0:
		return false
	mags[s] = WeaponDefs.DEFS[s].mag
	reserves[s] = WeaponDefs.DEFS[s].reserve
	reloading = false
	busy = false
	select(s, true)
	return true
