class_name Bot
extends CharacterBody3D
## Combat bot: sight/hearing, navmesh pathing, burst fire with difficulty-driven aim error.

signal died(bot: Bot, attacker: Node)
enum S { IDLE, PATROL, ALERT, ENGAGE, SEARCH }

var team := "RED"
var alive := true
var hp := 100.0
var max_hp := 100.0
var weapon_id := "carbine"
var wdef: Dictionary = {}
var hum: Humanoid
var params: Dictionary = {}
var state := S.PATROL
var frozen := false           # stands still, never shoots (training dummy)
var passive := false          # walks but never shoots (moving target)
var patrol_points: Array = []
var target: Node3D = null
var last_known := Vector3.ZERO
var has_last := false
var _see_time := 0.0
var _path: PackedVector3Array = PackedVector3Array()
var _path_i := 0
var _path_t := 0.0
var _goal := Vector3.ZERO
var _scan_t := 0.0
var _next_shot := 0.0
var _burst_left := 0
var _burst_pause := 0.0
var _strafe := 1.0
var _strafe_t := 0.0
var _crouch_goal := 0.0
var _yaw_goal := 0.0
var _search_t := 0.0
var _gun_hp_show := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _push := Vector3.ZERO
var _noise_cd := 0.0
var display_name := "BOT"


func setup(p_team: String, p_weapon: String, color: Color, outfit: int = 0) -> void:
	team = p_team
	weapon_id = p_weapon
	for d in WeaponDefs.DEFS:
		if d.id == p_weapon:
			wdef = d
	params = SessionState.difficulty_params()
	max_hp = 100.0 * params.hp
	hp = max_hp
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	hum = Humanoid.new()
	hum.owner_actor = self
	add_child(hum)
	hum.build(color, outfit)
	hum.equip(p_weapon)
	add_to_group("bots")
	add_to_group("actors")
	_yaw_goal = rotation.y
	_last_pos = global_position


func hit_rids() -> Array:
	var out: Array = [get_rid()]
	for a in hum.hit_areas:
		out.append(a.get_rid())
	return out


func eye_pos() -> Vector3:
	return global_position + Vector3(0, lerpf(1.62, 1.05, hum.crouch), 0)


func aim_point(t: Node3D, head_chance: float = 0.0) -> Vector3:
	var h := 1.2
	if t is Player:
		h = lerpf(1.25, 0.8, (t as Player).crouch_t)
		if randf() < head_chance:
			h = lerpf(1.62, 1.05, (t as Player).crouch_t)
	elif t is Bot:
		h = 1.25 if randf() > head_chance else 1.62
	return t.global_position + Vector3(0, h, 0)


# ------------------------------------------------------------------ perception
func hear(pos: Vector3, source: Node) -> void:
	if not alive or frozen or passive:
		return
	if source and "team" in source and source.team == team:
		return
	if state != S.ENGAGE:
		last_known = pos
		has_last = true
		state = S.ALERT
		_goal = pos
		_path_t = 0.0


## Squad callout: teammates nearby are alerted and approach from the side (flank).
func _callout(pos: Vector3) -> void:
	for a in get_tree().get_nodes_in_group("actors"):
		if a == self or not (a is Bot) or a.team != team or not a.alive or a.state == S.ENGAGE:
			continue
		if a.frozen or a.passive or a.global_position.distance_to(global_position) > 28.0:
			continue
		var line: Vector3 = (pos - a.global_position)
		line.y = 0.0
		var side := line.normalized().cross(Vector3.UP) * (7.0 if randf() < 0.5 else -7.0)
		a.last_known = pos
		a.has_last = true
		a.state = S.ALERT
		a._goal = pos + side
		a._path_t = 0.0


func _can_see(t: Node3D) -> bool:
	var to := aim_point(t)
	var from := eye_pos()
	var d := from.distance_to(to)
	var st: float = float(t.get("stealth")) if t.get("stealth") != null else 1.0
	if d > 70.0 * st:
		return false
	var fwd := -global_transform.basis.z
	var dirn := (to - from).normalized()
	if d > 3.0 and fwd.dot(dirn) < cos(deg_to_rad(65.0)):
		return false
	var ex := hit_rids()
	var res := Combat.ray(get_world_3d(), from, to, ex, 1)
	if res.get("hit", false) and (res.position as Vector3).distance_to(to) > 0.6:
		return false
	return true


func _scan() -> void:
	var best: Node3D = null
	var bd := 1e9
	for a in get_tree().get_nodes_in_group("actors"):
		if a == self or not is_instance_valid(a) or a.get("alive") != true:
			continue
		if a.get("team") == team:
			continue
		var d := global_position.distance_squared_to(a.global_position)
		if d < bd and _can_see(a):
			bd = d
			best = a
	if best:
		if target != best or state != S.ENGAGE:
			if state != S.ENGAGE:
				_see_time = 0.0
				_callout(best.global_position)
		target = best
		state = S.ENGAGE
		last_known = best.global_position
		has_last = true
	elif state == S.ENGAGE:
		state = S.SEARCH
		_search_t = 6.0
		_goal = last_known
		_path_t = 0.0
		target = null


# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	if not alive:
		velocity.y -= 20.0 * delta
		velocity.x = move_toward(velocity.x, 0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 8.0 * delta)
		move_and_slide()
		return
	_noise_cd = maxf(0.0, _noise_cd - delta)
	if frozen:
		velocity = Vector3(0, velocity.y - 20.0 * delta, 0) + _push
		_push = _push.lerp(Vector3.ZERO, delta * 8.0)
		move_and_slide()
		_idle_pose(delta)
		return
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.18 + randf() * 0.1
		_scan()
	var wish := Vector3.ZERO
	var speed: float = 3.2 * params.speed
	match state:
		S.PATROL, S.IDLE:
			if _goal == Vector3.ZERO or global_position.distance_to(_goal) < 1.2:
				_pick_patrol()
			wish = _follow_path(delta, _goal)
			speed = 2.6 * params.speed
			hum.crouch = move_toward(hum.crouch, 0.0, delta * 4.0)
		S.ALERT:
			wish = _follow_path(delta, _goal)
			speed = 4.2 * params.speed
			if global_position.distance_to(_goal) < 1.5:
				state = S.SEARCH
				_search_t = 5.0
		S.SEARCH:
			_search_t -= delta
			wish = _follow_path(delta, _goal)
			speed = 3.0 * params.speed
			if global_position.distance_to(_goal) < 1.5:
				_yaw_goal += delta * 1.6
			if _search_t <= 0.0:
				state = S.PATROL
				_goal = Vector3.ZERO
		S.ENGAGE:
			wish = _engage(delta)
			speed = 3.0 * params.speed
	# movement
	var v: Vector3 = wish * speed
	velocity.x = move_toward(velocity.x, v.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, v.z, 14.0 * delta)
	velocity.y -= 20.0 * delta if not is_on_floor() else 0.0
	velocity += _push
	_push = _push.lerp(Vector3.ZERO, delta * 8.0)
	move_and_slide()
	# face movement or target
	if state != S.ENGAGE and Vector2(velocity.x, velocity.z).length() > 0.3:
		_yaw_goal = atan2(-velocity.x, -velocity.z)
	rotation.y = lerp_angle(rotation.y, _yaw_goal, clampf(delta * (9.0 if state == S.ENGAGE else 5.0), 0.0, 1.0))
	# locomotion animation
	var local_v := global_transform.basis.inverse() * velocity
	hum.move_speed = Vector2(velocity.x, velocity.z).length()
	hum.crouch = move_toward(hum.crouch, _crouch_goal, delta * 4.0)
	# stuck handling
	if state != S.ENGAGE and wish.length() > 0.1:
		if global_position.distance_to(_last_pos) < 0.03:
			_stuck_t += delta
			if _stuck_t > 1.0:
				_stuck_t = 0.0
				_goal = Vector3.ZERO
				_path = PackedVector3Array()
				_yaw_goal += randf_range(-1.5, 1.5)
		else:
			_stuck_t = 0.0
	_last_pos = global_position


func _idle_pose(delta: float) -> void:
	hum.move_speed = 0.0
	hum.crouch = move_toward(hum.crouch, _crouch_goal, delta * 4.0)


func _pick_patrol() -> void:
	if patrol_points.is_empty():
		_goal = global_position + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
	else:
		_goal = patrol_points.pick_random()
	_path_t = 0.0


func _follow_path(delta: float, goal: Vector3) -> Vector3:
	_path_t -= delta
	if _path_t <= 0.0 or _path.is_empty():
		_path_t = 0.6
		var map := get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, global_position, goal, true)
		_path_i = 1 if _path.size() > 1 else 0
	var dest := goal
	if _path.size() > 1:
		while _path_i < _path.size() - 1 and Vector2(global_position.x - _path[_path_i].x, global_position.z - _path[_path_i].z).length() < 0.6:
			_path_i += 1
		dest = _path[mini(_path_i, _path.size() - 1)]
	var d := dest - global_position
	d.y = 0.0
	if d.length() < 0.15:
		return Vector3.ZERO
	return _avoid(d.normalized())


func _avoid(dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 1.0, 1)
	if space.intersect_ray(q).is_empty():
		return dir
	for ang in [0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var d2 := dir.rotated(Vector3.UP, ang)
		var q2 := PhysicsRayQueryParameters3D.create(from, from + d2 * 1.0, 1)
		if space.intersect_ray(q2).is_empty():
			return d2
	return Vector3.ZERO


func _preferred_range() -> float:
	match weapon_id:
		"shotgun": return 6.0
		"pistol": return 10.0
		"knife", "fists": return 1.3
	return 14.0


func _engage(delta: float) -> Vector3:
	if target == null or not is_instance_valid(target) or target.get("alive") != true:
		state = S.SEARCH
		_search_t = 4.0
		return Vector3.ZERO
	_see_time += delta
	var to := target.global_position - global_position
	var flat := Vector3(to.x, 0, to.z)
	var dist := flat.length()
	_yaw_goal = atan2(-flat.x, -flat.z)
	var ap := aim_point(target)
	hum.look_pitch = clampf(atan2(ap.y - eye_pos().y, dist), -0.6, 0.6)
	var pref := _preferred_range()
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = randf_range(0.8, 2.2)
		_strafe = [-1.0, 1.0, 0.0].pick_random()
		_crouch_goal = 1.0 if (dist > 12.0 and randf() < 0.3) else 0.0
	var wish := Vector3.ZERO
	var fwd := flat.normalized()
	var side := fwd.cross(Vector3.UP)
	if weapon_id == "knife" or weapon_id == "fists":
		wish = _follow_path(delta, target.global_position)
		if dist < 1.8:
			_melee()
		return wish
	if dist > pref + 4.0:
		wish += fwd
	elif dist < pref - 3.0:
		wish -= fwd * 0.8
	wish += side * _strafe * 0.8
	if _crouch_goal > 0.5:
		wish *= 0.0
	wish = _avoid(wish.normalized()) * minf(wish.length(), 1.0) if wish.length() > 0.01 else wish
	# shooting
	if not passive and _see_time > params.react:
		_shoot_logic(delta, dist)
	return wish


func _shoot_logic(delta: float, dist: float) -> void:
	_burst_pause -= delta
	var now := Time.get_ticks_msec() * 0.001
	if _burst_left <= 0:
		if _burst_pause <= 0.0:
			_burst_left = int(params.burst) + randi() % 2
			if weapon_id == "shotgun":
				_burst_left = 1
			_burst_pause = 0.0
		return
	if now < _next_shot:
		return
	# only fire when roughly facing target
	var fwd := -global_transform.basis.z
	var tdir := (target.global_position - global_position)
	tdir.y = 0
	if fwd.dot(tdir.normalized()) < 0.92:
		return
	_next_shot = now + wdef.interval * (1.8 if weapon_id == "carbine" else 1.3) * (1.0 + 0.3 * float(3 - SessionState.difficulty) / 3.0)
	_burst_left -= 1
	if _burst_left <= 0:
		_burst_pause = randf_range(0.5, 1.4) * (1.2 - 0.2 * SessionState.difficulty)
	_fire(dist)


func _fire(dist: float) -> void:
	var from := hum.muzzle_global()
	var ap := aim_point(target, 0.08 + 0.05 * SessionState.difficulty)
	var base := (ap - from).normalized()
	var err: float = params.aim * (1.0 + dist / 35.0) * (1.4 if Vector2(velocity.x, velocity.z).length() > 1.0 else 1.0)
	if _crouch_goal > 0.5:
		err *= 0.7
	var b := Basis.looking_at(base, Vector3.UP)
	var ex := hit_rids()
	var pellets: int = wdef.get("pellets", 1)
	var any_hit := false
	for i in pellets:
		var dir := Combat.spread_dir(b, err if pellets == 1 else err + 2.2)
		var res := Combat.ballistic_ray(get_world_3d(), from, dir, float(wdef.get("bullet_speed", 760.0)), wdef.range, ex)
		var endp: Vector3 = res.position if res.has("position") else from + dir * wdef.range
		if res.get("hit", false):
			Combat.apply(res, wdef.damage * params.dmg * 0.8, res.get("direction", dir), self, weapon_id)
		if i < 2:
			FX.tracer(from, endp, 0.012)
	FX.fire_flash(hum.muzzle_flash)
	Sfx.play_at(wdef.sound, from, 0.0, 0.06, 120.0, 12.0)
	hum.firing_kick = 1.0
	FX.muzzle_smoke(from, -hum.weapon.get_node("Muzzle").global_transform.basis.z if hum.weapon else Vector3.FORWARD, 0.6)
	if wdef.get("eject", false):
		var e := hum.weapon.get_node_or_null("Eject") as Node3D
		if e:
			FX.eject_casing(e.global_position, e.global_transform.basis)
	Combat.noise(get_tree(), from, 45.0, self)
	# supersonic crack near the player
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl and target != pl:
		var d := pl.global_position.distance_to(from)
		if d < 30.0 and randf() < 0.3:
			Sfx.play_at("whiz", pl.global_position + Vector3(randf_range(-1, 1), 1.5, randf_range(-1, 1)), -8.0, 0.2, 12.0, 3.0)


func _melee() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now < _next_shot or target == null:
		return
	_next_shot = now + 0.9
	hum.firing_kick = 2.0
	Sfx.play_at("swish", global_position + Vector3(0, 1.3, 0), -2.0)
	if target.global_position.distance_to(global_position) < 2.0 and target.has_method("apply_hit"):
		target.apply_hit("TORSO", wdef.damage * params.dmg * 0.8, target.global_position + Vector3.UP, (target.global_position - global_position).normalized(), self, weapon_id)


# ------------------------------------------------------------------ damage
func apply_hit(zone: String, dmg: float, pos: Vector3, dir: Vector3, attacker: Node, wid: String) -> void:
	if not alive:
		return
	hp -= dmg
	hum.show_xray(zone, 2.4)
	hum.apply_flinch(zone, dmg)
	FX.blood_splat(pos, -dir, clampf(dmg / 30.0, 0.5, 2.0), dir)
	Sfx.play_at("flesh_hit", pos, -2.0, 0.1, 40.0, 4.0)
	if attacker and attacker is Node3D and state != S.ENGAGE and not frozen and not passive and attacker != self:
		if "team" in attacker and attacker.team == team:
			pass
		else:
			last_known = (attacker as Node3D).global_position
			has_last = true
			state = S.ALERT
			_goal = last_known
			_path_t = 0.0
	if hp <= 0.0:
		die(attacker, dir, zone)


func push(v: Vector3) -> void:
	_push += v


func die(attacker: Node, dir: Vector3, zone: String = "TORSO") -> void:
	if not alive:
		return
	alive = false
	remove_from_group("bots")
	collision_layer = 0
	hum.die(dir)
	hum.show_xray(zone, 2.4)
	velocity = dir * 3.0
	died.emit(self, attacker)
	FX.blood_drip(global_position + Vector3(0, 0.2, 0))
	get_tree().create_timer(0.9).timeout.connect(func(): if is_instance_valid(self): FX.blood_splat(global_position + Vector3(0, 0.2, 0), Vector3.UP, 1.5))
	get_tree().create_timer(14.0).timeout.connect(func():
		if is_instance_valid(self):
			var tw := create_tween()
			tw.tween_property(self, "position:y", position.y - 1.2, 1.5)
			tw.tween_callback(queue_free))
