class_name ViewModel
extends Node3D
## First-person viewmodel: weapon holder, two IK-driven gloved arms, procedural animation (sway, bob, recoil, reload, melee, medical).

signal anim_event(event_name: String)

var cam: Camera3D
var holder: Node3D
var weapon: Node3D
var weapon_id := ""
var def: Dictionary = {}
var rhand: HandRig
var lhand: HandRig
var props: Node3D

# --- animation state (tweened by sequences)
var anim_pos := Vector3.ZERO
var anim_rot := Vector3.ZERO          # degrees
var lh_pos := Vector3.ZERO            # offsets in weapon space
var lh_rot := Vector3.ZERO
var rh_pos := Vector3.ZERO
var rh_rot := Vector3.ZERO
var free_w_l := 0.0                   # blend towards "free" (view-space) hand placement
var free_w_r := 0.0
var fl_pos := Vector3(-0.14, -0.2, -0.3)
var fl_rot := Vector3(0, 0, 0)
var fr_pos := Vector3(0.14, -0.2, -0.3)
var fr_rot := Vector3(0, 0, 0)
var lh_curl := 0.5
var rh_curl := 0.6
var mag_off := Vector3.ZERO
var aim_t := 0.0
var sprint_t := 0.0
var crouch_t := 0.0
var move_speed := 0.0
var move_phase := 0.0
var wall_push := 0.0
var wounded_arm := 0.0         # shaking when arm injured
var busy := false
var _gen := 0
var _rec_pos := Vector3.ZERO
var _rec_vel := Vector3.ZERO
var _rec_rot := Vector3.ZERO
var _rec_rvel := Vector3.ZERO
var _sway_rot := Vector3.ZERO
var _sway_target := Vector3.ZERO
var _sway_pos := Vector3.ZERO
var _land := 0.0
var _time := 0.0
var _hip := Vector3.ZERO
var _ads := Vector3.ZERO
var _mag_base := Vector3.ZERO
var _mag_rot_base := Vector3.ZERO
var _extra_nodes := {}
var arm_ghost_t := 0.0

const SHOULDER_L := Vector3(-0.2, -0.3, 0.05)
const SHOULDER_R := Vector3(0.2, -0.3, 0.05)
const WEAPON_SCALE := 0.88


func setup(camera: Camera3D) -> void:
	cam = camera
	cam.add_child(self)
	name = "ViewModel"
	holder = Node3D.new()
	holder.name = "Holder"
	add_child(holder)
	rhand = HandRig.new()
	rhand.name = "RightHand"
	add_child(rhand)
	rhand.build(false)
	rhand.shoulder = SHOULDER_R
	rhand.pole = Vector3(0.6, -1.0, 0.5)
	lhand = HandRig.new()
	lhand.name = "LeftHand"
	add_child(lhand)
	lhand.build(true)
	lhand.shoulder = SHOULDER_L
	lhand.pole = Vector3(-0.6, -1.0, 0.5)
	props = Node3D.new()
	props.name = "Props"
	add_child(props)
	_build_props()
	Gfx.set_layers_recursive(self, 1)


# ------------------------------------------------------------ equip
func equip(slot: int, instant: bool = false) -> void:
	_gen += 1
	var g := _gen
	def = WeaponDefs.get_def(slot)
	if weapon:
		weapon.queue_free()
		weapon = null
	weapon_id = def.id
	weapon = WeaponModels.build(def.id, def.get("variant", ""))
	weapon.scale = Vector3.ONE * WEAPON_SCALE
	holder.add_child(weapon)
	_hip = def.hip
	var sight := weapon.get_node_or_null("Sight") as Node3D
	var ads_dist: float = def.get("ads_dist", 0.22)
	if sight:
		_ads = Vector3(0, 0, -ads_dist) - sight.position * WEAPON_SCALE
	else:
		_ads = _hip
	_reset_offsets()
	_set_grip_poses()
	var mag := weapon.get_node_or_null("Mag") as Node3D
	if mag:
		_mag_base = mag.position
		_mag_rot_base = mag.rotation_degrees
	if not instant:
		anim_pos = Vector3(0.02, -0.28, 0.04)
		anim_rot = Vector3(-35, 12, 14)
		busy = true
		Sfx.play_ui("draw", -8.0)
		var tw := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).set_parallel(true)
		tw.tween_property(self, "anim_pos", Vector3.ZERO, 0.42)
		tw.tween_property(self, "anim_rot", Vector3.ZERO, 0.42)
		await tw.finished
		if g == _gen:
			busy = false
			if def.type == "gun":
				_slide_back_if_empty()


func _reset_offsets() -> void:
	anim_pos = Vector3.ZERO
	anim_rot = Vector3.ZERO
	lh_pos = Vector3.ZERO
	lh_rot = Vector3.ZERO
	rh_pos = Vector3.ZERO
	rh_rot = Vector3.ZERO
	free_w_l = 0.0
	free_w_r = 0.0
	mag_off = Vector3.ZERO
	busy = false
	for k in _extra_nodes:
		(_extra_nodes[k] as Node3D).visible = false
	for h in [rhand, lhand]:
		(h as HandRig).set_xray(0.0)
	_hide_props()


## Grip poses per weapon (hand curl + whether the hand is on the weapon or free).
func _set_grip_poses() -> void:
	match weapon_id:
		"carbine":
			rh_curl = 0.8
			lh_curl = 0.6
			free_w_l = 0.0
			free_w_r = 0.0
		"pistol":
			rh_curl = 0.8
			lh_curl = 0.75
		"shotgun":
			rh_curl = 0.8
			lh_curl = 0.6
		"knife":
			rh_curl = 0.85
			lh_curl = 0.35
			free_w_l = 1.0
			fl_pos = Vector3(-0.17, -0.2, -0.28)
			fl_rot = Vector3(-8, -12, 6)
		"fists":
			rh_curl = 1.0
			lh_curl = 1.0
			free_w_l = 1.0
			free_w_r = 1.0
			fl_pos = Vector3(-0.15, -0.17, -0.3)
			fl_rot = Vector3(0, 10, 0)
			fr_pos = Vector3(0.15, -0.17, -0.3)
			fr_rot = Vector3(0, -10, 0)
	rhand.set_pose_curl(rh_curl)
	lhand.set_pose_curl(lh_curl)
	rhand.snap_curl()
	lhand.snap_curl()


func _slide_back_if_empty() -> void:
	pass


func set_slide_locked(locked: bool) -> void:
	var s := weapon.get_node_or_null("Slide") as Node3D if weapon else null
	if s:
		s.position.z = 0.045 if locked else 0.0
	var b := weapon.get_node_or_null("Bolt") as Node3D if weapon else null
	if b:
		b.position.z = 0.04 if locked else 0.0


func get_marker(marker_name: String) -> Node3D:
	if weapon == null:
		return null
	return weapon.get_node_or_null(marker_name) as Node3D


# ------------------------------------------------------------ per-frame
func feed_look(rel: Vector2) -> void:
	_sway_target += Vector3(-rel.y * 0.06, -rel.x * 0.06, rel.x * 0.04)
	_sway_target = _sway_target.limit_length(7.0)


func land_kick(strength: float) -> void:
	_land = clampf(strength, 0.0, 1.0)


func _process(delta: float) -> void:
	if weapon == null:
		return
	delta = minf(delta, 1.0 / 40.0)  # keeps the explicit-Euler recoil springs stable at low frame rates
	_time += delta
	# sway spring
	_sway_target = _sway_target.lerp(Vector3.ZERO, clampf(delta * 7.0, 0.0, 1.0))
	_sway_rot = _sway_rot.lerp(_sway_target, clampf(delta * 11.0, 0.0, 1.0))
	# recoil springs
	_rec_vel += (-_rec_pos * 260.0 - _rec_vel * 22.0) * delta
	_rec_pos += _rec_vel * delta
	_rec_rvel += (-_rec_rot * 230.0 - _rec_rvel * 20.0) * delta
	_rec_rot += _rec_rvel * delta
	_land = move_toward(_land, 0.0, delta * 2.8)
	var aim := aim_t * aim_t * (3.0 - 2.0 * aim_t)
	var moving := clampf(move_speed / 4.0, 0.0, 1.5)
	var bob_amp := lerpf(1.0, 0.18, aim)
	var bob := Vector3(cos(move_phase * 0.5) * 0.0045, absf(sin(move_phase * 0.5)) * -0.007, 0.0) * moving * bob_amp
	var breath := Vector3(sin(_time * 1.3) * 0.0006, sin(_time * 1.9) * 0.0009, 0) * lerpf(1.0, 0.35, aim)
	var shake := Vector3.ZERO
	if wounded_arm > 0.0:
		shake = Vector3(sin(_time * 23.0), cos(_time * 19.0), sin(_time * 17.0)) * 0.0011 * wounded_arm
	var sprint_pos := Vector3(0.03, -0.1, 0.0)
	var sprint_rot := Vector3(14.0, 38.0, -8.0)
	if def.type == "melee":
		sprint_rot = Vector3(10.0, 12.0, -6.0)
		sprint_pos = Vector3(0.0, -0.05, 0.02)
	var base := _hip.lerp(_ads, aim)
	var pos := base + bob + breath + shake + _rec_pos + anim_pos + sprint_pos * sprint_t + Vector3(0, -0.012, 0.0) * crouch_t
	pos += Vector3(_sway_rot.y, -_sway_rot.x, 0.0) * -0.0016 * lerpf(1.0, 0.3, aim)
	pos.y += -_land * 0.03
	var rot := _sway_rot * lerpf(0.9, 0.35, aim) + _rec_rot + anim_rot + sprint_rot * sprint_t
	rot.z += sin(move_phase * 0.5) * 1.1 * moving * bob_amp
	# wall clearance: pull back and tilt up
	pos.z += wall_push * 0.22
	pos.y += wall_push * -0.04
	rot.x += wall_push * 28.0
	holder.position = pos
	holder.rotation_degrees = Vector3(rot.x, rot.y, rot.z)
	var mag := weapon.get_node_or_null("Mag") as Node3D
	if mag:
		mag.position = _mag_base + mag_off
	# hands
	_update_hand(rhand, false)
	_update_hand(lhand, true)
	rhand.set_pose_curl(rh_curl)
	lhand.set_pose_curl(lh_curl)
	# finger idle micro-motion
	if rhand._curl_target > 0.3:
		rhand._curl_target += sin(_time * 1.7) * 0.012
	var wf := lhand.hand_pivot.get_node_or_null("Hand/WatchFace") as MeshInstance3D
	if wf:
		var mm := wf.material_override as StandardMaterial3D
		if mm:
			pass


func _update_hand(h: HandRig, left: bool) -> void:
	var marker_name := "LeftGrip" if left else "RightGrip"
	var mk := weapon.get_node_or_null(marker_name) as Node3D
	var off_pos := lh_pos if left else rh_pos
	var off_rot := lh_rot if left else rh_rot
	var w: float = free_w_l if left else free_w_r
	var xf_w := Transform3D()
	if mk:
		var local := Transform3D(mk.transform.basis * Basis.from_euler(off_rot * (PI / 180.0)), mk.position + off_pos)
		xf_w = holder.transform * weapon.transform * local
		xf_w.basis = xf_w.basis.orthonormalized()
	else:
		w = 1.0
	var fp: Vector3 = fl_pos if left else fr_pos
	var fr: Vector3 = fl_rot if left else fr_rot
	var xf_f := Transform3D(Basis.from_euler(fr * (PI / 180.0)), fp)
	var xf := xf_w
	if w >= 0.999:
		xf = xf_f
	elif w > 0.001:
		xf = xf_w.interpolate_with(xf_f, w)
	# free hand also follows holder anim for melee swings
	h.solve(xf.origin, xf.basis)


# ------------------------------------------------------------ fire
func fire_kick(def_kick: float, pitch: float) -> void:
	_rec_vel += Vector3(randf_range(-0.12, 0.12), randf_range(0.02, 0.1), def_kick * 22.0)
	_rec_rvel += Vector3(pitch * 18.0, randf_range(-6.0, 6.0), randf_range(-8.0, 8.0))
	var s := weapon.get_node_or_null("Slide") as Node3D
	if s:
		var tw := create_tween()
		tw.tween_property(s, "position:z", 0.04, 0.02)
		tw.tween_property(s, "position:z", 0.0, 0.07)
	var b := weapon.get_node_or_null("Bolt") as Node3D
	if b:
		var tw2 := create_tween()
		tw2.tween_property(b, "position:z", 0.045, 0.02)
		tw2.tween_property(b, "position:z", 0.0, 0.06)
	var tr := weapon.get_node_or_null("Trigger") as Node3D
	if tr:
		var tw3 := create_tween()
		tw3.tween_property(tr, "position:z", 0.004, 0.02)
		tw3.tween_property(tr, "position:z", 0.0, 0.06)


func cancel() -> void:
	_gen += 1
	busy = false


# ------------------------------------------------------------ sequence helper
## steps: Array of [duration, {prop: value}, optional Callable, optional trans]
func _seq(steps: Array) -> bool:
	_gen += 1
	var g := _gen
	busy = true
	for st in steps:
		var dur: float = st[0]
		var props_d: Dictionary = st[1]
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if st.size() > 3:
			tw.set_trans(st[3])
		for p in props_d:
			tw.tween_property(self, p, props_d[p], dur)
		if props_d.is_empty():
			tw.tween_interval(dur)
		if st.size() > 2 and st[2] is Callable:
			(st[2] as Callable).call()
		await tw.finished
		if g != _gen:
			return false
	busy = false
	return true


func _snd(sound: String, db: float = -4.0) -> Callable:
	return func(): Sfx.play_ui(sound, db)


# ------------------------------------------------------------ reload
func play_reload(empty: bool, finished_cb: Callable) -> void:
	match weapon_id:
		"shotgun":
			_reload_shotgun(finished_cb)
		"pistol":
			_reload_mag(empty, finished_cb, true)
		_:
			_reload_mag(empty, finished_cb, false)


func _reload_mag(empty: bool, finished_cb: Callable, pistol: bool) -> void:
	var mw := get_marker("MagWell")
	var lg := get_marker("LeftGrip")
	var to_mag: Vector3 = (mw.position - lg.position) if (mw and lg) else Vector3(0, -0.1, 0.3)
	var pouch := to_mag + Vector3(-0.08, -0.14, 0.12)
	var tilt := Vector3(-8, -14, 22) if not pistol else Vector3(-6, -10, 16)
	var steps := []
	steps.append([0.22, {"anim_rot": tilt, "anim_pos": Vector3(-0.015, 0.0, 0.02), "lh_pos": to_mag * 0.6 + Vector3(0, 0.0, 0), "lh_curl": 0.4}])
	steps.append([0.12, {"lh_pos": to_mag + Vector3(-0.012, 0.03, 0.0), "lh_curl": 0.78}, _snd("mag_out", -3.0)])
	steps.append([0.2, {"mag_off": Vector3(0, -0.2, 0.02), "lh_pos": to_mag + Vector3(-0.01, -0.14, 0.02)}, func(): _drop_mag()])
	steps.append([0.28, {"lh_pos": pouch, "lh_curl": 0.2, "mag_off": Vector3(0, 0.0, 0.0)}, func(): _set_mag_visible(false)])
	steps.append([0.2, {"lh_pos": pouch + Vector3(0.0, 0.0, -0.01), "lh_curl": 0.8}, func(): _set_mag_visible(true)])
	steps.append([0.26, {"lh_pos": to_mag + Vector3(-0.01, -0.12, 0.02), "mag_off": Vector3(0, -0.12, 0.0)}])
	steps.append([0.2, {"lh_pos": to_mag + Vector3(-0.01, 0.0, 0.0), "mag_off": Vector3.ZERO, "anim_pos": Vector3(-0.015, 0.012, 0.02)}, _snd("mag_in", -2.0), Tween.TRANS_BACK])
	steps.append([0.1, {"anim_pos": Vector3(-0.015, 0.0, 0.02)}])
	if empty:
		if pistol:
			steps.append([0.18, {"lh_pos": to_mag + Vector3(0.0, 0.07, -0.05), "lh_curl": 0.45}])
			steps.append([0.1, {}, func(): _release_slide()])
			steps.append([0.16, {"lh_pos": Vector3.ZERO, "lh_curl": 0.65, "anim_rot": Vector3.ZERO, "anim_pos": Vector3.ZERO}, _snd("bolt_rack", -3.0)])
		else:
			steps.append([0.2, {"lh_pos": Vector3(0.0, 0.07, 0.36), "lh_rot": Vector3(0, 0, 0), "lh_curl": 0.35, "anim_rot": tilt * 0.5}])
			steps.append([0.1, {"lh_pos": Vector3(0.0, 0.07, 0.4)}, func(): _pull_bolt()])
			steps.append([0.14, {"lh_pos": Vector3(0.0, 0.07, 0.36)}, func(): _release_slide()])
			steps.append([0.2, {"lh_pos": Vector3.ZERO, "lh_curl": 0.7, "anim_rot": Vector3.ZERO, "anim_pos": Vector3.ZERO}, _snd("bolt_rack", -3.0)])
	else:
		steps.append([0.3, {"lh_pos": Vector3.ZERO, "lh_curl": 0.7, "anim_rot": Vector3.ZERO, "anim_pos": Vector3.ZERO}])
	var ok: bool = await _seq(steps)
	lh_pos = Vector3.ZERO if ok else lh_pos
	if ok:
		finished_cb.call(true)


func _pull_bolt() -> void:
	var b := weapon.get_node_or_null("Bolt") as Node3D
	if b:
		var tw := create_tween()
		tw.tween_property(b, "position:z", 0.04, 0.06)
	Sfx.play_ui("bolt_rack", -3.0)


func _release_slide() -> void:
	var b := weapon.get_node_or_null("Bolt") as Node3D
	if b:
		var tw := create_tween()
		tw.tween_property(b, "position:z", 0.0, 0.04)
	var s := weapon.get_node_or_null("Slide") as Node3D
	if s:
		var tw2 := create_tween()
		tw2.tween_property(s, "position:z", 0.0, 0.04)


func _set_mag_visible(v: bool) -> void:
	var mag := weapon.get_node_or_null("Mag") as Node3D
	if mag:
		mag.visible = v


func _drop_mag() -> void:
	var mag := weapon.get_node_or_null("Mag") as Node3D
	if mag == null:
		return
	var rb := RigidBody3D.new()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.026, 0.12, 0.05)
	col.shape = bs
	rb.add_child(col)
	var copy := mag.duplicate() as Node3D
	copy.position = Vector3(0, 0.0, 0)
	copy.rotation = Vector3.ZERO
	rb.add_child(copy)
	copy.position = Vector3(0, -0.06, 0)
	cam.get_tree().current_scene.add_child(rb)
	rb.global_transform = mag.global_transform
	rb.linear_velocity = cam.global_transform.basis * Vector3(-0.3, -1.0, 0.5)
	rb.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	rb.collision_layer = 0
	rb.collision_mask = 1
	var t := rb.get_tree().create_timer(5.0)
	t.timeout.connect(rb.queue_free)
	# drop the "empty" mag visually only for a moment, the new one slides in later


func _reload_shotgun(finished_cb: Callable) -> void:
	var mw := get_marker("MagWell")
	var lg := get_marker("LeftGrip")
	var to_port: Vector3 = (mw.position - lg.position) if (mw and lg) else Vector3(0, -0.04, 0.27)
	var steps := []
	steps.append([0.25, {"anim_rot": Vector3(-12, -8, 38), "anim_pos": Vector3(-0.03, 0.01, 0.03), "lh_pos": to_port, "lh_curl": 0.3}])
	var shells_needed: int = def.mag
	var st := {"n": 0}
	steps.append([0.1, {}])
	# repeat inserting shells; system tells us how many via callback chain: we play 2 loops per call (system calls repeatedly)
	steps.append([0.2, {"lh_pos": to_port + Vector3(-0.02, -0.07, 0.0), "lh_curl": 0.6}])
	steps.append([0.18, {"lh_pos": to_port, "lh_curl": 0.5}, _snd("mag_in", -6.0)])
	steps.append([0.3, {"lh_pos": Vector3.ZERO, "lh_curl": 0.72, "anim_rot": Vector3.ZERO, "anim_pos": Vector3.ZERO}])
	var ok: bool = await _seq(steps)
	if ok:
		finished_cb.call(true)


func play_pump() -> void:
	var p := weapon.get_node_or_null("Pump") as Node3D
	if p == null:
		return
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.25)
	tw.tween_callback(func(): Sfx.play_ui("shotgun_pump", -2.0))
	tw.tween_property(p, "position:z", 0.12, 0.14)
	tw.tween_property(p, "position:z", 0.0, 0.14)
	var tw2 := create_tween().set_trans(Tween.TRANS_SINE)
	tw2.tween_interval(0.25)
	tw2.tween_property(self, "lh_pos", Vector3(0, 0, 0.12), 0.14)
	tw2.tween_property(self, "lh_pos", Vector3.ZERO, 0.14)


# ------------------------------------------------------------ inspect
func play_inspect() -> void:
	var steps := []
	if def.type == "gun":
		steps.append([0.35, {"anim_rot": Vector3(8, 52, 26), "anim_pos": Vector3(-0.08, 0.04, 0.06), "lh_pos": Vector3(0.0, -0.04, 0.0), "lh_curl": 0.4}])
		steps.append([0.9, {"anim_rot": Vector3(-6, 128, 18), "anim_pos": Vector3(-0.1, 0.02, 0.05)}])
		steps.append([0.8, {"anim_rot": Vector3(18, 12, -22), "anim_pos": Vector3(-0.05, 0.03, 0.05), "lh_curl": 0.8}])
		steps.append([0.4, {"anim_rot": Vector3.ZERO, "anim_pos": Vector3.ZERO, "lh_pos": Vector3.ZERO, "lh_curl": 0.7}])
	elif weapon_id == "knife":
		steps.append([0.3, {"anim_rot": Vector3(-20, 20, 70), "anim_pos": Vector3(-0.05, 0.05, 0.02)}])
		steps.append([0.45, {"anim_rot": Vector3(10, -30, -120), "anim_pos": Vector3(-0.06, 0.06, 0.0)}])
		steps.append([0.35, {"anim_rot": Vector3(-30, 40, 180), "rh_curl": 0.6}])
		steps.append([0.4, {"anim_rot": Vector3.ZERO, "anim_pos": Vector3.ZERO, "rh_curl": 0.85}])
	else:
		steps.append([0.35, {"fl_pos": Vector3(-0.06, -0.12, -0.28), "fr_pos": Vector3(0.06, -0.12, -0.28), "fl_rot": Vector3(0, 30, 20), "fr_rot": Vector3(0, -30, -20), "lh_curl": 0.2, "rh_curl": 0.2}])
		steps.append([0.8, {"fl_rot": Vector3(0, 30, 200), "fr_rot": Vector3(0, -30, -200)}])
		steps.append([0.4, {"fl_pos": Vector3(-0.15, -0.17, -0.3), "fr_pos": Vector3(0.15, -0.17, -0.3), "fl_rot": Vector3(0, 10, 0), "fr_rot": Vector3(0, -10, 0), "lh_curl": 1.0, "rh_curl": 1.0}])
	_seq(steps)


# ------------------------------------------------------------ melee
var _melee_combo := 0

func play_melee(hit_cb: Callable) -> void:
	_melee_combo = (_melee_combo + 1) % 3
	var steps := []
	if weapon_id == "knife":
		match _melee_combo:
			0:   # right-to-left slash
				steps.append([0.1, {"anim_rot": Vector3(-12, -42, 40), "anim_pos": Vector3(0.11, 0.04, 0.05)}])
				steps.append([0.1, {"anim_rot": Vector3(8, 55, -48), "anim_pos": Vector3(-0.19, -0.03, -0.08)}, hit_cb, Tween.TRANS_QUART])
				steps.append([0.26, {"anim_rot": Vector3.ZERO, "anim_pos": Vector3.ZERO}])
			1:   # backhand slash
				steps.append([0.1, {"anim_rot": Vector3(-8, 50, -30), "anim_pos": Vector3(-0.16, 0.0, 0.04)}])
				steps.append([0.1, {"anim_rot": Vector3(6, -52, 36), "anim_pos": Vector3(0.12, -0.04, -0.08)}, hit_cb, Tween.TRANS_QUART])
				steps.append([0.26, {"anim_rot": Vector3.ZERO, "anim_pos": Vector3.ZERO}])
			_:   # thrust
				steps.append([0.1, {"anim_rot": Vector3(5, 0, 0), "anim_pos": Vector3(0.0, -0.02, 0.18)}])
				steps.append([0.09, {"anim_rot": Vector3(-4, 0, 0), "anim_pos": Vector3(-0.05, 0.02, -0.2)}, hit_cb, Tween.TRANS_QUART])
				steps.append([0.28, {"anim_rot": Vector3.ZERO, "anim_pos": Vector3.ZERO}])
	else:
		var right := _melee_combo % 2 == 0
		var key_pos := "fr_pos" if right else "fl_pos"
		var key_rot := "fr_rot" if right else "fl_rot"
		var rest_pos: Vector3 = Vector3(0.15, -0.17, -0.3) if right else Vector3(-0.15, -0.17, -0.3)
		var rest_rot: Vector3 = Vector3(0, -10, 0) if right else Vector3(0, 10, 0)
		var wind: Vector3 = rest_pos + Vector3(0.05 if right else -0.05, 0.0, 0.1)
		var hit: Vector3 = Vector3(0.0 if right else 0.0, -0.01, -0.62)
		steps.append([0.09, {key_pos: wind, key_rot: Vector3(0, -25 if right else 25, 0)}])
		steps.append([0.08, {key_pos: hit, key_rot: Vector3(-10, 0, 0), "anim_rot": Vector3(2, -4 if right else 4, 0)}, hit_cb, Tween.TRANS_QUART])
		steps.append([0.24, {key_pos: rest_pos, key_rot: rest_rot, "anim_rot": Vector3.ZERO}])
	_seq(steps)
	Sfx.play_ui("swish", -6.0)


# ------------------------------------------------------------ grenade
func play_grenade(release_cb: Callable, done_cb: Callable) -> void:
	var gren: Node3D = _get_extra("grenade", _make_grenade_model)
	gren.visible = true
	var hold_right := true
	var steps := []
	steps.append([0.28, {"anim_pos": Vector3(0.04, -0.3, 0.08), "anim_rot": Vector3(-30, 10, 10), "free_w_r": 1.0, "fr_pos": Vector3(0.1, -0.18, -0.25), "free_w_l": 1.0, "fl_pos": Vector3(-0.05, -0.17, -0.25), "rh_curl": 0.8, "lh_curl": 0.6}])
	steps.append([0.2, {"fl_pos": Vector3(-0.0, -0.15, -0.22), "fl_rot": Vector3(0, 30, 0)}, _snd("grenade_pin", -2.0)])
	steps.append([0.2, {"fl_pos": Vector3(-0.2, -0.1, -0.16)}])
	steps.append([0.28, {"fr_pos": Vector3(0.21, -0.02, 0.02), "fr_rot": Vector3(25, -20, 0), "fl_pos": Vector3(-0.15, -0.2, -0.28)}])
	steps.append([0.1, {"fr_pos": Vector3(0.1, 0.02, -0.5), "fr_rot": Vector3(-30, 0, 0), "rh_curl": 0.2}, release_cb, Tween.TRANS_QUART])
	steps.append([0.35, {"free_w_r": 0.0, "free_w_l": 0.0, "anim_pos": Vector3.ZERO, "anim_rot": Vector3.ZERO, "rh_curl": 0.6, "lh_curl": 0.7}, func(): gren.visible = false])
	var ok: bool = await _seq(steps)
	_set_grip_poses()
	if ok:
		done_cb.call()


func _make_grenade_model() -> Node3D:
	var g := Node3D.new()
	var prof := [Vector2(0.0, -0.034), Vector2(0.026, -0.03), Vector2(0.03, -0.012), Vector2(0.03, 0.012), Vector2(0.026, 0.03), Vector2(0.012, 0.036), Vector2(0.0, 0.037)]
	var body := Gfx.mi(g, Gfx.lathe(prof, 20), Gfx.pbr("fabric_camo", 0.04, Color(0.9, 1.0, 0.8), 0.2, 0.55, 0.4), Vector3.ZERO)
	for i in 5:
		Gfx.box(g, Vector3(0, -0.02 + i * 0.012, 0), Vector3(0.062, 0.0016, 0.062), Gfx.flat(Color(0.01, 0.015, 0.01), 0, 0.8), 0.0008)
	Gfx.cyl_y(g, Vector3(0, 0.044, 0), 0.0075, 0.0075, 0.018, Gfx.pbr("gunmetal", 0.1, Color.WHITE, 1.0), 12)
	Gfx.box(g, Vector3(0.016, 0.03, 0.0), Vector3(0.006, 0.08, 0.012), Gfx.pbr("gunmetal", 0.1, Color(1.4, 1.4, 1.4), 1.0), 0.001, Vector3(0, 0, -10)) # spoon
	var pin := Gfx.box(g, Vector3(0.0, 0.04, 0.0), Vector3(0.03, 0.003, 0.003), Gfx.flat(Color(0.8, 0.7, 0.2), 1.0, 0.3), 0.001)
	pin.name = "Pin"
	g.position = Vector3(0, -0.05, -0.02)
	_attach_to_hand(g, rhand)
	return g


func _attach_to_hand(n: Node3D, h: HandRig) -> void:
	n.position = Vector3(0, -0.01, -0.05)
	h.hand_root.add_child(n)
	n.visible = false


func _get_extra(key: String, maker: Callable) -> Node3D:
	if not _extra_nodes.has(key):
		_extra_nodes[key] = maker.call()
	return _extra_nodes[key]


# ------------------------------------------------------------ medical
func _build_props() -> void:
	# Cloth roll in right hand + wrap rings on arms/legs + leg & torso props shown during treatment
	var cloth := Gfx.pbr("fabric_dark", 0.05, Color(5.5, 5.5, 5.2), 0.0, 1.0, 1.0)
	var roll := Node3D.new()
	roll.name = "BandageRoll"
	_attach_prop_to_hand(roll)
	Gfx.cyl_y(roll, Vector3.ZERO, 0.024, 0.024, 0.05, cloth, 20).rotation_degrees = Vector3(0, 0, 90)
	Gfx.cyl_y(roll, Vector3.ZERO, 0.012, 0.012, 0.052, Gfx.flat(Color(0.15, 0.15, 0.15), 0, 0.7), 12).rotation_degrees = Vector3(0, 0, 90)
	_extra_nodes["roll"] = roll
	roll.visible = false
	# wrap rings on forearms
	for h in [rhand, lhand]:
		var rings := Node3D.new()
		rings.name = "Wrap"
		h.fore_mesh.add_child(rings)
		for i in 9:
			var ring := Gfx.cyl_y(rings, Vector3(0, -0.12 + i * 0.026, 0), 0.049, 0.047, 0.03, cloth, 20)
			ring.visible = false
			ring.rotation_degrees = Vector3(0, i * 30.0, (i % 2) * 6 - 3)
			var blood := Gfx.cyl_y(ring, Vector3.ZERO, 0.0495, 0.0475, 0.012, Gfx.flat(Color(0.35, 0.02, 0.02, 0.85), 0, 0.5), 20)
			blood.visible = i % 3 == 1
	# leg prop (thigh + knee + shin + boot), seen below the camera while treating legs
	var leg := Node3D.new()
	leg.name = "LegProp"
	props.add_child(leg)
	var pants := Gfx.pbr("fabric_camo", 0.3, Color(1.25, 1.25, 1.25), 0.0, 1.0, 1.0)
	Gfx.mi(leg, _cyl_mesh(0.085, 0.07, 0.46), pants, Vector3(0, 0, 0), Vector3(-72, 0, 0))
	Gfx.mi(leg, _cyl_mesh(0.07, 0.055, 0.44), pants, Vector3(0, -0.06, -0.38), Vector3(-100, 0, 0))
	Gfx.box(leg, Vector3(0, -0.02, -0.17), Vector3(0.11, 0.04, 0.09), Gfx.pbr("rubber", 0.1, Color.WHITE), 0.015, Vector3(-72, 0, 0)) # knee pad
	Gfx.box(leg, Vector3(0, -0.16, -0.64), Vector3(0.09, 0.09, 0.26), Gfx.pbr("leather", 0.15, Color(1, 1, 1), 0.0, 0.7), 0.02)
	leg.position = Vector3(0.1, -0.46, -0.4)
	leg.visible = false
	_extra_nodes["leg"] = leg
	# torso prop: plate carrier chest seen from above
	var torso := Node3D.new()
	torso.name = "TorsoProp"
	props.add_child(torso)
	var vest := Gfx.pbr("fabric_dark", 0.2, Color(1.6, 1.6, 1.6), 0.0, 1.0, 1.0)
	Gfx.box(torso, Vector3(0, 0, 0), Vector3(0.42, 0.06, 0.28), vest, 0.02)
	for i in 3:
		Gfx.box(torso, Vector3(-0.1 + i * 0.1, 0.035, -0.03), Vector3(0.08, 0.016, 0.1), Gfx.flat(Color(0.03, 0.03, 0.03), 0, 0.8), 0.006)
	Gfx.box(torso, Vector3(-0.15, 0.035, 0.07), Vector3(0.09, 0.02, 0.08), Gfx.flat(Color(0.5, 0.02, 0.02), 0, 0.4), 0.01)
	torso.position = Vector3(0, -0.5, -0.32)
	torso.rotation_degrees = Vector3(-30, 0, 0)
	torso.visible = false
	_extra_nodes["torso"] = torso
	# head strip for head bandage
	var strip := Node3D.new()
	strip.name = "HeadStrip"
	props.add_child(strip)
	for i in 3:
		Gfx.box(strip, Vector3(0, 0, 0), Vector3(0.9, 0.09, 0.004), cloth, 0.001, Vector3(0, 0, i * 25 - 25))
	strip.position = Vector3(0, 0, -0.14)
	strip.visible = false
	_extra_nodes["head"] = strip


func _cyl_mesh(r0: float, r1: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = 20
	return c


func _attach_prop_to_hand(n: Node3D) -> void:
	n.position = Vector3(0.0, 0.0, -0.06)
	rhand.hand_root.add_child(n)


func _hide_props() -> void:
	for k in ["leg", "torso", "head", "roll"]:
		if _extra_nodes.has(k):
			(_extra_nodes[k] as Node3D).visible = false
	for h in [rhand, lhand]:
		for r in (h as HandRig).fore_mesh.get_node("Wrap").get_children():
			(r as Node3D).visible = false


func _show_rings(h: HandRig, count: int) -> void:
	var idx := 0
	for r in h.fore_mesh.get_node("Wrap").get_children():
		(r as Node3D).visible = idx < count
		idx += 1


## zone: "HEAD", "TORSO", "L_ARM", "R_ARM", "L_LEG", "R_LEG". Returns via done_cb(true) when applied.
func play_bandage(zone: String, apply_cb: Callable, done_cb: Callable) -> void:
	var roll := _extra_nodes["roll"] as Node3D
	var steps := []
	var holster := Vector3(0.0, -0.35, 0.06)
	var kind := "ARM"
	if zone.ends_with("LEG"):
		kind = "LEG"
	elif zone == "TORSO":
		kind = "TORSO"
	elif zone == "HEAD":
		kind = "HEAD"
	var base_free := {"free_w_l": 1.0, "free_w_r": 1.0}
	steps.append([0.32, {"anim_pos": holster, "anim_rot": Vector3(-40, 0, 12), "free_w_l": 1.0, "free_w_r": 1.0,
		"fl_pos": Vector3(-0.16, -0.18, -0.3), "fr_pos": Vector3(0.14, -0.17, -0.3), "lh_curl": 0.5, "rh_curl": 0.7}, func(): roll.visible = true; Sfx.play_ui("bandage_rip", -4.0)])
	match kind:
		"ARM":
			var left_arm := zone == "L_ARM"
			var wounded := lhand if left_arm else rhand
			var other := rhand if left_arm else lhand
			var wound_key := "fl_" if left_arm else "fr_"
			var work_key := "fr_" if left_arm else "fl_"
			var sgn := -1.0 if left_arm else 1.0
			# raise wounded forearm in front of face, working hand wraps around it
			steps.append([0.38, {wound_key + "pos": Vector3(0.0 * sgn, -0.09, -0.34), wound_key + "rot": Vector3(-60, 20 * -sgn, 70 * -sgn),
				work_key + "pos": Vector3(-0.12 * sgn, -0.15, -0.28)}])
			for i in 5:
				var cnt := (i + 1) * 2
				steps.append([0.34, {work_key + "pos": Vector3(0.02 * sgn, -0.07 + 0.012 * i, -0.27) if i % 2 == 0 else Vector3(-0.08 * sgn, -0.16 + 0.012 * i, -0.3),
					work_key + "rot": Vector3(-20, 0, (30 if i % 2 == 0 else -30))}, func(): _show_rings(wounded, cnt); Sfx.play_ui("bandage_wrap", -9.0)])
			steps.append([0.2, {}, apply_cb])
			steps.append([0.4, {wound_key + "pos": Vector3(0.14 * sgn * -1.0, -0.17, -0.3), wound_key + "rot": Vector3.ZERO, work_key + "pos": Vector3(-0.15 * sgn, -0.17, -0.3), work_key + "rot": Vector3.ZERO}])
		"LEG":
			var lg := _extra_nodes["leg"] as Node3D
			steps.append([0.36, {"anim_rot": Vector3(-40, 0, 12)}, func(): lg.visible = true; _tilt_view(true)])
			for i in 5:
				steps.append([0.34, {"fr_pos": Vector3(0.05, -0.34 - i * 0.006, -0.42 + (i % 2) * 0.06), "fr_rot": Vector3(-50, 0, 20 * (1 if i % 2 == 0 else -1)),
					"fl_pos": Vector3(0.17, -0.33, -0.42 + (i % 2) * 0.03), "fl_rot": Vector3(-50, 0, -10)}, func(): Sfx.play_ui("bandage_wrap", -9.0)])
			steps.append([0.2, {}, apply_cb])
			steps.append([0.2, {}, func(): lg.visible = false; _tilt_view(false)])
		"TORSO":
			var tp := _extra_nodes["torso"] as Node3D
			steps.append([0.3, {}, func(): tp.visible = true; _tilt_view(true)])
			for i in 4:
				steps.append([0.4, {"fr_pos": Vector3(-0.02 + (i % 2) * 0.1, -0.33, -0.28 - (i % 2) * 0.04), "fr_rot": Vector3(-65, 0, 20),
					"fl_pos": Vector3(-0.12, -0.34, -0.3), "fl_rot": Vector3(-60, 0, -20)}, func(): Sfx.play_ui("bandage_wrap", -9.0)])
			steps.append([0.2, {}, apply_cb])
			steps.append([0.2, {}, func(): tp.visible = false; _tilt_view(false)])
		"HEAD":
			var hs := _extra_nodes["head"] as Node3D
			steps.append([0.4, {"fr_pos": Vector3(0.22, 0.05, -0.2), "fr_rot": Vector3(-80, -20, 30), "fl_pos": Vector3(-0.22, 0.05, -0.2), "fl_rot": Vector3(-80, 20, -30)}])
			steps.append([0.1, {}, func(): hs.visible = true; hs.rotation_degrees = Vector3(0, 0, 0)])
			for i in 4:
				steps.append([0.3, {"fr_pos": Vector3(0.2 - i * 0.02, 0.1, -0.22), "fl_pos": Vector3(-0.2 + i * 0.02, 0.1, -0.22)}, func(): Sfx.play_ui("bandage_wrap", -9.0); var tw := create_tween(); tw.tween_property(hs, "rotation_degrees:z", randf_range(-25, 25), 0.28)])
			steps.append([0.2, {}, apply_cb])
			steps.append([0.2, {}, func(): hs.visible = false])
	steps.append([0.35, {"anim_pos": Vector3.ZERO, "anim_rot": Vector3.ZERO, "free_w_l": 0.0, "free_w_r": 0.0, "rh_curl": 0.6, "lh_curl": 0.7}, func(): roll.visible = false; _hide_props()])
	var ok: bool = await _seq(steps)
	_set_grip_poses()
	if kind != "ARM" and ok:
		_tilt_view(false)
	if ok:
		done_cb.call()


var view_tilt_cb: Callable
func _tilt_view(down: bool) -> void:
	if view_tilt_cb.is_valid():
		view_tilt_cb.call(down)


## Brief X-ray look at a hurt arm: sleeve turns transparent, skeleton glows.
func xray_arm(left: bool, seconds: float) -> void:
	var h := lhand if left else rhand
	var tw := create_tween()
	tw.tween_method(func(v): h.set_xray(v), 0.0, 1.0, 0.18)
	h.flash_hurt(1.0)
	tw.tween_interval(seconds)
	tw.tween_method(func(v): h.set_xray(v), 1.0, 0.0, 0.5)
	tw.tween_callback(func(): h.flash_hurt(0.0))
