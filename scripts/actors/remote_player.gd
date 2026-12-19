class_name RemotePlayer
extends Node3D
## Network avatar of another player: interpolated humanoid whose hit areas report hits to the server.

var pid := 0
var team := "RED"
var display_name := "PLAYER"
var alive := true
var hum: Humanoid
var hp := 100.0
var _target := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _last := Vector3.ZERO
var weapon_id := "carbine"


func setup(p_id: int, p_name: String, p_team: String) -> void:
	pid = p_id
	display_name = p_name
	team = p_team
	add_to_group("actors")
	_build()


func _build() -> void:
	if hum:
		hum.queue_free()
	hum = Humanoid.new()
	hum.owner_actor = self
	add_child(hum)
	hum.build(Color(0.2, 0.45, 0.95) if team == "BLUE" else Color(0.9, 0.2, 0.15), 3 if team == "BLUE" else 0)
	hum.equip(weapon_id)
	var tag := Label3D.new()
	tag.text = display_name
	tag.font_size = 48
	tag.pixel_size = 0.004
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 2.15, 0)
	tag.modulate = Color(0.5, 0.8, 1.0) if team == "BLUE" else Color(1.0, 0.5, 0.45)
	tag.outline_size = 8
	add_child(tag)
	alive = true


func hit_rids() -> Array:
	var out: Array = []
	for a in hum.hit_areas:
		out.append(a.get_rid())
	return out


func net_state(pos: Vector3, yaw: float, pitch: float, crouch: float, wid: String, is_alive: bool) -> void:
	_target = pos
	_yaw = yaw
	_pitch = pitch
	hum.crouch = crouch
	if wid != weapon_id and wid != "":
		weapon_id = wid
		hum.equip(wid)
	if is_alive and not alive:
		revive()
	if alive and not is_alive:
		die(Vector3.BACK)


func revive() -> void:
	_build()
	global_position = _target


func die(dir: Vector3) -> void:
	if not alive:
		return
	alive = false
	hum.die(dir)


func play_fx(wid: String, origin: Vector3, dir: Vector3) -> void:
	var d: Dictionary = WeaponDefs.DEFS[0]
	for x in WeaponDefs.DEFS:
		if x.id == wid:
			d = x
	if d.get("type", "gun") != "gun":
		return
	Sfx.play_at(d.get("sound", "shot_carbine"), origin, 0.0, 0.06, 120.0, 12.0)
	FX.fire_flash(hum.muzzle_flash)
	hum.firing_kick = 1.0
	FX.tracer(origin, origin + dir * 60.0, 0.012)


func apply_hit(zone: String, dmg: float, pos: Vector3, dir: Vector3, attacker: Node, wid: String) -> void:
	if not alive:
		return
	if attacker is Player:
		Net.report_hit(pid, zone, wid, (attacker as Player).cam.global_position, pos, dmg)
		hum.show_xray(zone, 2.4)
		hum.apply_flinch(zone, dmg)
		FX.blood_splat(pos, -dir, clampf(dmg / 30.0, 0.5, 2.0), dir)
		Sfx.play_at("flesh_hit", pos, -2.0, 0.1, 40.0, 4.0)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-14.0 * delta)
	var before := global_position
	global_position = global_position.lerp(_target, k)
	rotation.y = lerp_angle(rotation.y, _yaw, k)
	if hum and alive:
		hum.look_pitch = clampf(_pitch, -0.6, 0.6)
		hum.move_speed = (global_position - before).length() / maxf(delta, 0.001)
