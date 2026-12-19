class_name Player
extends CharacterBody3D
## First-person operator: movement, lean, wounds per body zone, bleeding, bandages, death.

signal died(attacker: Node)
signal hurt(zone: String, from_dir: Vector3)
signal xray(zone: String, seconds: float)
signal message(text: String)
signal wheel_changed

const WALK := 3.6
const SPRINT := 6.4
const CROUCH_SPEED := 1.9
const GRAVITY := 22.0
const ZONES := ["HEAD", "TORSO", "L_ARM", "R_ARM", "L_LEG", "R_LEG"]

var team := "BLUE"
var alive := true
var hp := 100.0
var max_hp := 100.0
var god_mode := false
var bleed := {}                  # zone -> level 1..3
var wound_dmg := {}              # zone -> accumulated damage shown on HUD
var bandages := {"HEAD": 3, "TORSO": 3, "ARM": 3, "LEG": 3}
var cam: Camera3D
var head: Node3D
var vm: ViewModel
var ws: WeaponSystem
var col: CollisionShape3D
var yaw := 0.0
var pitch := 0.0
var kick_pitch := 0.0
var kick_yaw := 0.0
var ads_t := 0.0
var sprint_t := 0.0
var crouch_t := 0.0
var lean_t := 0.0
var speed_h := 0.0
var _phase := 0.0
var _step_acc := 0.0
var _bob_t := 0.0
var _shake := 0.0
var _was_air := false
var _fall_speed := 0.0
var _bleed_tick := 0.0
var _drip := 0.0
var _regen_block := 0.0
var wheel_open := false
var wheel_vec := Vector2.ZERO
var wheel_sel := ""
var busy_heal := false
var paused_input := false
var dead_t := 0.0
var _push_vel := Vector3.ZERO
var _limp := 0.0
var _arm_wound := 0.0
var _head_dizzy := 0.0
var max_bandages := 3
var infinite_bandages := false
var armor_mult := 1.0
var bandage_base := 3
var carrying_bomb := false
var sneak_t := 0.0
var stealth := 1.0          # multiplier on how far bots can see this player
var interacting := false    # holding plant/defuse
var mantling := false
var _auto_sprint := false
var _w_tap := -10.0
var head_y_stand := 1.62
var head_y_crouch := 1.02
var has_xray_hud := true


func _ready() -> void:
	add_to_group("player")
	add_to_group("actors")
	collision_layer = 2
	collision_mask = 1
	col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	head = Node3D.new()
	head.position = Vector3(0, head_y_stand, 0)
	add_child(head)
	cam = Camera3D.new()
	cam.fov = SessionState.fov
	cam.near = 0.03
	cam.far = 400.0
	cam.current = true
	head.add_child(cam)
	vm = ViewModel.new()
	vm.setup(cam)
	var fill := OmniLight3D.new()
	fill.name = "VmFill"
	fill.position = Vector3(0.1, 0.15, -0.1)
	fill.omni_range = 1.6
	fill.light_energy = 1.4
	fill.light_color = Color(1.0, 0.96, 0.9)
	fill.shadow_enabled = false
	cam.add_child(fill)
	vm.view_tilt_cb = func(down: bool): _tilt_view(down)
	ws = WeaponSystem.new()
	ws.name = "Weapons"
	add_child(ws)
	ws.setup(self, vm, cam)
	var listener := AudioListener3D.new()
	cam.add_child(listener)
	listener.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


var _tilt := 0.0
var _tilt_target := 0.0
func _tilt_view(down: bool) -> void:
	_tilt_target = -0.35 if down else 0.0


func input_blocked() -> bool:
	return paused_input or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or wheel_open or busy_heal or interacting or mantling


func sprint_blocked() -> bool:
	return sprint_t > 0.55


func arm_penalty() -> float:
	return _arm_wound


func _unhandled_input(event: InputEvent) -> void:
	if not alive or paused_input:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		if wheel_open:
			wheel_vec = (wheel_vec + rel * 0.6).limit_length(120.0)
			_update_wheel_sel()
			return
		var sens: float = SessionState.mouse_sensitivity * lerpf(1.0, 0.55, ads_t)
		yaw -= rel.x * sens
		pitch = clampf(pitch - rel.y * sens, -1.5, 1.5)
		vm.feed_look(rel)


func _update_wheel_sel() -> void:
	if wheel_vec.length() < 25.0:
		wheel_sel = ""
	else:
		var a := fposmod(atan2(wheel_vec.x, -wheel_vec.y), TAU)
		wheel_sel = ZONES[int(round(a / (TAU / 6.0))) % 6]
	wheel_changed.emit()


func category(zone: String) -> String:
	if zone.ends_with("ARM"):
		return "ARM"
	if zone.ends_with("LEG"):
		return "LEG"
	return zone


func add_recoil(p: float, y: float) -> void:
	var s := 0.0174533
	pitch += p * s
	yaw += y * s
	kick_pitch += p * s * 0.6
	kick_yaw += y * s * 0.4


func shake(k: float) -> void:
	_shake = maxf(_shake, k)


func push(v: Vector3) -> void:
	_push_vel += v


func hit_rids() -> Array:
	return []


func zone_from_hit(pos: Vector3) -> String:
	var h := pos.y - global_position.y
	var total := 1.8 - crouch_t * 0.6
	var r := h / total
	if r > 0.86:
		return "HEAD"
	if r > 0.5:
		var lat := (pos - global_position).dot(global_transform.basis.x)
		if absf(lat) > 0.24:
			return "R_ARM" if lat > 0 else "L_ARM"
		return "TORSO"
	return "L_LEG" if (pos - global_position).dot(global_transform.basis.x) < 0.0 else "R_LEG"


# ------------------------------------------------------------------ damage
func _fresh_bandages() -> Dictionary:
	var n := 3 + (1 if SessionState.has_gear("bandage") else 0)
	return {"HEAD": n, "TORSO": n, "ARM": n, "LEG": n}


func apply_gear() -> void:
	armor_mult = 0.8 if SessionState.has_gear("armor") else 1.0
	bandages = _fresh_bandages()
	max_bandages = bandages["HEAD"]


func apply_hit(zone: String, dmg: float, pos: Vector3, dir: Vector3, attacker: Node, wid: String) -> void:
	if not alive or god_mode:
		return
	if wid != "fall":
		dmg *= armor_mult
	hp -= dmg
	_regen_block = 6.0
	wound_dmg[zone] = wound_dmg.get(zone, 0.0) + dmg
	var from_dir := -dir
	hurt.emit(zone, from_dir)
	Sfx.play_ui("flesh_hit", -2.0)
	shake(clampf(dmg / 40.0, 0.15, 0.7))
	add_recoil(-dmg * 0.04, randf_range(-0.8, 0.8))
	var cat := category(zone)
	# bleeding chance scales with damage; explosions and knives always cut
	var chance := clampf(dmg / 30.0, 0.3, 1.0)
	if wid == "knife" or wid == "grenade":
		chance = 1.0
	if randf() < chance:
		bleed[zone] = mini(bleed.get(zone, 0) + 1, 3)
		message.emit("BLEEDING / %s" % zone.replace("_", " "))
	match cat:
		"ARM":
			_arm_wound = 1.0
			vm.wounded_arm = 1.0
			vm.xray_arm(zone == "L_ARM", 2.2)
			xray.emit(zone, 2.2)
		"LEG":
			_limp = 1.0
			xray.emit(zone, 2.2)
			_stumble()
		"HEAD":
			_head_dizzy = 4.0
			Sfx.deafen(2.0 + dmg * 0.04)
			xray.emit(zone, 2.2)
		_:
			xray.emit(zone, 2.2)
	if hp <= 0.0:
		hp = 0.0
		die(attacker)


func _stumble() -> void:
	var tw := create_tween()
	tw.tween_property(self, "kick_pitch", kick_pitch - 0.08, 0.08)


func die(attacker: Node) -> void:
	if not alive:
		return
	alive = false
	ws.enabled = false
	vm.visible = false
	wheel_open = false
	busy_heal = false
	dead_t = 0.0
	died.emit(attacker)


func respawn(at: Transform3D) -> void:
	global_transform = at
	yaw = at.basis.get_euler().y
	pitch = 0.0
	velocity = Vector3.ZERO
	hp = max_hp
	bleed.clear()
	wound_dmg.clear()
	bandages = _fresh_bandages()
	_arm_wound = 0.0
	_limp = 0.0
	vm.wounded_arm = 0.0
	alive = true
	vm.visible = true
	ws.enabled = true
	ws.refill()
	ws.select(ws.slot, true)
	head.rotation = Vector3.ZERO
	cam.rotation = Vector3.ZERO
	busy_heal = false
	wheel_open = false
	_head_dizzy = 0.0


# ------------------------------------------------------------------ medical
func _unhandled_key_input(event: InputEvent) -> void:
	pass


func _process(delta: float) -> void:
	if not alive:
		dead_t += delta
		head.rotation.z = lerpf(head.rotation.z, 0.9, delta * 2.0)
		head.position.y = lerpf(head.position.y, 0.25, delta * 3.0)
		cam.fov = lerpf(cam.fov, 70.0, delta)
		return
	# medical wheel
	if Input.is_action_just_pressed("medical") and not busy_heal and not ws.busy and not paused_input:
		wheel_open = true
		wheel_vec = Vector2.ZERO
		wheel_sel = ""
		Engine.time_scale = 0.35
		wheel_changed.emit()
	if wheel_open and Input.is_action_just_released("medical"):
		wheel_open = false
		Engine.time_scale = 1.0
		if wheel_sel != "":
			start_bandage(wheel_sel)
		wheel_changed.emit()
	# health regen after a while without bleeding
	_regen_block = maxf(0.0, _regen_block - delta)
	_head_dizzy = maxf(0.0, _head_dizzy - delta)
	if bleed.is_empty() and _regen_block <= 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + delta * 1.2)
	_bleed_tick += delta
	_drip -= delta
	if not bleed.is_empty():
		var total := 0
		for z in bleed:
			total += bleed[z]
		hp -= delta * 0.5 * total
		if _drip <= 0.0:
			_drip = 1.3 / float(total)
			FX.blood_drip(global_position + Vector3(0, 0.1, 0))
		if hp <= 0.0:
			hp = 0.0
			die(null)
			return
	_update_camera(delta)
	# viewmodel state
	vm.aim_t = ads_t
	vm.sprint_t = maxf(sprint_t, 0.85 if interacting else 0.0)
	vm.crouch_t = crouch_t
	vm.move_speed = speed_h if is_on_floor() else 0.0
	vm.move_phase = _phase
	vm.wounded_arm = _arm_wound * 0.9 + (0.0 if _head_dizzy <= 0.0 else 0.3)
	vm.wall_push = lerpf(vm.wall_push, _wall_ray(), clampf(delta * 12.0, 0.0, 1.0))


func start_bandage(zone: String) -> void:
	var cat := category(zone)
	var has_wound: bool = bleed.has(zone) or wound_dmg.get(zone, 0.0) > 0.0 or hp < max_hp
	if bandages.get(cat, 0) <= 0 and not infinite_bandages:
		message.emit("NO BANDAGES / %s" % cat)
		Sfx.play_ui("empty_click")
		return
	if not has_wound:
		message.emit("NO WOUND / %s" % zone.replace("_", " "))
		return
	busy_heal = true
	ws.busy = true
	ws.reloading = false
	vm.play_bandage(zone, func():
		if not infinite_bandages:
			bandages[cat] -= 1
		bleed.erase(zone)
		wound_dmg[zone] = 0.0
		hp = minf(max_hp, hp + 14.0)
		if cat == "ARM":
			var other := "R_ARM" if zone == "L_ARM" else "L_ARM"
			if not bleed.has(other):
				_arm_wound = 0.0
		if cat == "LEG":
			var other2 := "R_LEG" if zone == "L_LEG" else "L_LEG"
			if not bleed.has(other2):
				_limp = 0.0
		message.emit("BANDAGE APPLIED / %s" % zone.replace("_", " ")),
		func():
			busy_heal = false
			ws.busy = false
			ws.changed.emit())


func _wall_ray() -> float:
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * 0.85
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var r := space.intersect_ray(q)
	if r.is_empty():
		return 0.0
	return clampf(1.0 - from.distance_to(r.position) / 0.85, 0.0, 1.0)


# ------------------------------------------------------------------ movement
func _physics_process(delta: float) -> void:
	if not alive:
		velocity.x = move_toward(velocity.x, 0.0, delta * 10.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 10.0)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	rotation.y = yaw
	if mantling:
		return
	var blocked := paused_input or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	var in_dir := Vector2.ZERO
	if not blocked:
		in_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var want_crouch := (Input.is_action_pressed("crouch") and not blocked) or interacting
	if not want_crouch and crouch_t > 0.0 and _ceiling_blocked():
		want_crouch = true
	crouch_t = move_toward(crouch_t, 1.0 if want_crouch else 0.0, delta * 6.0)
	var cap := col.shape as CapsuleShape3D
	cap.height = lerpf(1.8, 1.2, crouch_t)
	col.position.y = cap.height * 0.5
	var want_ads := Input.is_action_pressed("aim") and not blocked and not busy_heal and not ws.busy and not wheel_open
	if Input.is_action_just_pressed("move_forward") and not blocked:
		var nowt := Time.get_ticks_msec() * 0.001
		if nowt - _w_tap < 0.28:
			_auto_sprint = true
		_w_tap = nowt
	if in_dir.y > -0.3:
		_auto_sprint = false
	var want_sneak := Input.is_action_pressed("sneak") and not blocked and not busy_heal
	sneak_t = move_toward(sneak_t, 1.0 if want_sneak else 0.0, delta * 5.0)
	stealth = 1.0 - 0.55 * sneak_t - 0.3 * crouch_t
	var want_sprint := (Input.is_action_pressed("sprint") or _auto_sprint) and not want_sneak and in_dir.y < -0.3 and not want_ads and not want_crouch and not blocked and hp > 8.0 and is_on_floor()
	if ws.reloading and ws.def.get("shell_reload", false) == false:
		want_sprint = false
	sprint_t = move_toward(sprint_t, 1.0 if want_sprint else 0.0, delta * 4.0)
	ads_t = move_toward(ads_t, 1.0 if want_ads and sprint_t < 0.2 else 0.0, delta * (7.0 if ws.def.get("id", "") != "shotgun" else 5.0))
	var speed := lerpf(WALK, SPRINT, sprint_t)
	speed = lerpf(speed, CROUCH_SPEED, crouch_t)
	speed = lerpf(speed, minf(speed, 1.9), sneak_t)
	speed *= lerpf(1.0, 0.7, ads_t)
	speed *= 1.0 - 0.28 * _limp
	speed *= lerpf(1.0, 0.82, clampf(1.0 - hp / 35.0, 0.0, 1.0))
	if busy_heal:
		speed *= 0.55
	if wheel_open:
		in_dir = Vector2.ZERO
	var wish := (global_transform.basis * Vector3(in_dir.x, 0, in_dir.y)).normalized() * speed * minf(in_dir.length(), 1.0)
	var accel := 14.0 if is_on_floor() else 2.5
	velocity.x = move_toward(velocity.x, wish.x, accel * delta * speed * 0.9 + (30.0 * delta if wish.length() < 0.1 else 0.0))
	velocity.z = move_toward(velocity.z, wish.z, accel * delta * speed * 0.9 + (30.0 * delta if wish.length() < 0.1 else 0.0))
	velocity += _push_vel
	_push_vel = Vector3.ZERO
	if is_on_floor():
		if _was_air:
			var imp := clampf(-_fall_speed / 10.0, 0.0, 1.0)
			vm.land_kick(imp)
			kick_pitch -= imp * 0.05
			Sfx.play_ui("step_%d" % (randi() % 4), -2.0 + imp * 4.0)
			if _fall_speed < -13.0:
				apply_hit("L_LEG", (-_fall_speed - 13.0) * 5.0, global_position, Vector3.DOWN, null, "fall")
		velocity.y = 0.0
		if Input.is_action_just_pressed("jump") and not blocked and in_dir.y < -0.2 and _try_mantle():
			return
		if Input.is_action_just_pressed("jump") and not blocked and not wheel_open and crouch_t < 0.5 and not busy_heal:
			velocity.y = 6.6
	else:
		velocity.y -= GRAVITY * delta
		if Input.is_action_pressed("jump") and not blocked and in_dir.y < -0.2 and velocity.y < 3.0 and _try_mantle():
			return
	_was_air = not is_on_floor()
	_fall_speed = velocity.y
	move_and_slide()
	speed_h = Vector2(velocity.x, velocity.z).length()
	# footsteps + bob phase
	if is_on_floor() and speed_h > 0.5:
		_phase += delta * speed_h * 1.45
		_step_acc += delta * speed_h
		var stride := lerpf(2.1, 3.0, sprint_t)
		if _step_acc > stride * lerpf(1.0, 1.5, crouch_t):
			_step_acc = 0.0
			var vol := -10.0 + sprint_t * 5.0 - crouch_t * 7.0 - sneak_t * 12.0
			Sfx.play_ui("step_%d" % (randi() % 4), vol)
			Combat.noise(get_tree(), global_position, maxf(1.0, 6.0 + sprint_t * 12.0 - crouch_t * 4.0 - sneak_t * 4.5), self)
	# lean
	var lean_in := 0.0
	if not blocked and not wheel_open:
		lean_in = Input.get_axis("lean_left", "lean_right")
	if lean_in != 0.0 and _lean_blocked(lean_in):
		lean_in = 0.0
	lean_t = move_toward(lean_t, lean_in, delta * 5.0)


func _try_mantle() -> bool:
	if mantling:
		return false
	var space := get_world_3d().direct_space_state
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var base := global_position
	var low := PhysicsRayQueryParameters3D.create(base + Vector3(0, 0.45, 0), base + Vector3(0, 0.45, 0) + fwd * 0.9, 1)
	var r := space.intersect_ray(low)
	if r.is_empty():
		low = PhysicsRayQueryParameters3D.create(base + Vector3(0, 1.1, 0), base + Vector3(0, 1.1, 0) + fwd * 0.9, 1)
		r = space.intersect_ray(low)
		if r.is_empty():
			return false
	var wall_d: float = base.distance_to(Vector3(r.position.x, base.y, r.position.z))
	var top_from: Vector3 = base + fwd * (wall_d + 0.4) + Vector3(0, 2.6, 0)
	var down := PhysicsRayQueryParameters3D.create(top_from, top_from + Vector3.DOWN * 2.8, 1)
	var d := space.intersect_ray(down)
	if d.is_empty() or (d.normal as Vector3).y < 0.7:
		return false
	var h: float = d.position.y - base.y
	if h < 0.55 or h > 2.1:
		return false
	# headroom above the ledge
	var up := PhysicsRayQueryParameters3D.create(d.position + Vector3(0, 0.1, 0), d.position + Vector3(0, 1.7, 0), 1)
	if not space.intersect_ray(up).is_empty():
		return false
	mantling = true
	col.disabled = true
	velocity = Vector3.ZERO
	var start := global_position
	var rise := Vector3(start.x, d.position.y + 0.02, start.z)
	var end: Vector3 = Vector3(d.position.x, d.position.y + 0.02, d.position.z)
	var t1 := 0.18 + h * 0.16
	Sfx.play_ui("step_%d" % (randi() % 4), -3.0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", rise, t1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "kick_pitch", kick_pitch + 0.1, t1)
	tw.tween_property(self, "global_position", end, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		col.disabled = false
		mantling = false
		vm.land_kick(0.5)
		Sfx.play_ui("step_%d" % (randi() % 4), -1.0)
		velocity = fwd * 1.5)
	return true


func _lean_blocked(dir: float) -> bool:
	var space := get_world_3d().direct_space_state
	var from := head.global_position
	var to := from + global_transform.basis.x * dir * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return not space.intersect_ray(q).is_empty()


func _ceiling_blocked() -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), global_position + Vector3(0, 1.9, 0), 1)
	return not space.intersect_ray(q).is_empty()


func _update_camera(delta: float) -> void:
	kick_pitch = lerpf(kick_pitch, 0.0, clampf(delta * 9.0, 0.0, 1.0))
	kick_yaw = lerpf(kick_yaw, 0.0, clampf(delta * 9.0, 0.0, 1.0))
	_shake = maxf(0.0, _shake - delta * 1.8)
	_tilt = lerpf(_tilt, _tilt_target, clampf(delta * 5.0, 0.0, 1.0))
	var t := Time.get_ticks_msec() * 0.001
	var sh := Vector3(sin(t * 61.0), sin(t * 53.0 + 1.0), sin(t * 47.0 + 2.0)) * _shake * 0.025
	var dizzy := 0.0
	if _head_dizzy > 0.0:
		dizzy = sin(t * 2.2) * 0.012 * minf(_head_dizzy, 1.0)
	head.rotation = Vector3(pitch + kick_pitch * 0.5 + sh.x + _tilt + dizzy, 0, 0)
	cam.rotation.z = -lean_t * 0.2 + sh.z * 0.6 + sin(_phase * 0.5) * 0.004 * clampf(speed_h / 5.0, 0, 1) + dizzy * 0.5
	cam.rotation.y = kick_yaw * 0.5 + sh.y * 0.5
	var base_y := lerpf(head_y_stand, head_y_crouch, crouch_t)
	var bob_y := absf(sin(_phase * 0.5)) * -0.035 * clampf(speed_h / 5.0, 0.0, 1.0) * lerpf(1.0, 0.3, ads_t)
	head.position = Vector3(lean_t * 0.4, base_y + bob_y - (0.0 if is_on_floor() else 0.0), 0)
	var target_fov := SessionState.fov
	if ws.def.has("ads_fov"):
		target_fov = lerpf(SessionState.fov, ws.def.ads_fov, ads_t)
	target_fov += sprint_t * 5.0
	cam.fov = lerpf(cam.fov, target_fov, clampf(delta * 14.0, 0.0, 1.0))
	rotation.y = yaw
	if _limp > 0.0 and speed_h > 1.0:
		cam.rotation.z += sin(_phase * 0.5) * 0.015 * _limp
