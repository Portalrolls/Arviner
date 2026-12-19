class_name BombMode
extends Node
## BOMB DEFUSAL: attackers plant C4 on site A or B, defenders stop them. Round based.
## Player is always on team BLUE; SessionState.player_side picks attack or defense.

const FREEZE_T := 4.0
const ROUND_T := 100.0
const FUSE_T := 40.0
const SITE_R := 4.6

var game: Node
var atk := "BLUE"
var dfn := "RED"
var sites: Array = []
var state := "FREEZE"           # FREEZE, LIVE, PLANTED, END
var timer := 0.0
var round_n := 0
var wins := {"BLUE": 0, "RED": 0}
var bomb: C4 = null
var bomb_site := -1
var progress := 0.0
var prompt := ""
var banner_text := ""
var _round_bots: Array = []
var _site_nodes: Array = []
var _carrier: Bot = null
var _carrier_site := 0
var _plant_t := 0.0
var _defuser: Bot = null
var _defuse_t := 0.0
var _think := 0.0
var _hand_c4: C4 = null
var _end_t := 0.0
var _round_winner := ""
var _last_sec := -1


func begin() -> void:
	atk = "BLUE" if SessionState.player_side == "ATTACK" else "RED"
	dfn = "RED" if atk == "BLUE" else "BLUE"
	_pick_sites()
	_build_site_markers()
	start_round()


func _pick_sites() -> void:
	var m = game.map
	if "bomb_sites" in m and m.bomb_sites.size() >= 2:
		sites = m.bomb_sites.duplicate()
		return
	# choose two patrol points far apart on the defenders' half
	var spawn_c := Vector3.ZERO
	var arr: Array = m.spawns[dfn]
	for t in arr:
		spawn_c += (t as Transform3D).origin
	spawn_c /= float(arr.size())
	var pts: Array = m.patrol.duplicate()
	pts.sort_custom(func(a, b): return a.distance_to(spawn_c) < b.distance_to(spawn_c))
	var a: Vector3 = pts[0]
	var b: Vector3 = pts[1]
	for p in pts:
		if p.distance_to(a) > 14.0:
			b = p
			break
	sites = [a, b]


func _build_site_markers() -> void:
	var names := ["A", "B"]
	for i in sites.size():
		var s: Vector3 = sites[i]
		var root := Node3D.new()
		root.position = s
		game.add_child(root)
		var tor := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = SITE_R - 0.12
		tm.outer_radius = SITE_R
		tm.rings = 48
		tm.ring_segments = 6
		tor.mesh = tm
		tor.scale = Vector3(1, 0.05, 1)
		tor.position.y = 0.12
		tor.material_override = Gfx.flat(Color(1.0, 0.7, 0.1), 0.0, 0.5, Color(1.0, 0.6, 0.05), 2.5)
		tor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(tor)
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.05
		cm.height = 9.0
		beam.mesh = cm
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.albedo_color = Color(1.0, 0.75, 0.2, 0.35)
		beam.material_override = bm
		beam.position.y = 4.5
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(beam)
		var lb := Label3D.new()
		lb.text = names[i]
		lb.font_size = 160
		lb.pixel_size = 0.01
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.modulate = Color(1.0, 0.8, 0.2, 0.9)
		lb.outline_size = 24
		lb.position.y = 5.0
		root.add_child(lb)
		_site_nodes.append(root)


func _alive_count(team: String) -> int:
	var n := 0
	for b in _round_bots:
		if is_instance_valid(b) and b.alive and b.team == team:
			n += 1
	if team == "BLUE" and is_instance_valid(game.player) and game.player.alive:
		n += 1
	return n


func start_round() -> void:
	round_n += 1
	state = "FREEZE"
	timer = FREEZE_T
	progress = 0.0
	prompt = ""
	_plant_t = 0.0
	_defuse_t = 0.0
	_defuser = null
	_carrier = null
	_set_interacting(false)
	if is_instance_valid(bomb):
		bomb.queue_free()
	bomb = null
	bomb_site = -1
	for b in _round_bots:
		if is_instance_valid(b):
			game.bots.erase(b)
			game.stats.erase(b)
			b.queue_free()
	_round_bots.clear()
	var n: int = mini(SessionState.bots_per_team, 5)
	var map = game.map
	for i in n:
		var b: Bot = game.spawn_bot("RED", game._pick_weapon(), map.spawns["RED"][i % map.spawns["RED"].size()])
		_round_bots.append(b)
	for i in maxi(n - 1, 0):
		var b2: Bot = game.spawn_bot("BLUE", game._pick_weapon(), map.spawns["BLUE"][(i + 1) % map.spawns["BLUE"].size()])
		_round_bots.append(b2)
	var pl: Player = game.player
	pl.respawn(map.spawns["BLUE"][0])
	pl.apply_gear()
	pl.carrying_bomb = atk == "BLUE"
	game.hud.death_text = ""
	# assign roles
	var atk_bots: Array = []
	for b in _round_bots:
		b.frozen = true
		if b.team == atk:
			atk_bots.append(b)
	if atk == "RED" and not atk_bots.is_empty():
		_carrier = atk_bots[0]
	elif atk == "BLUE" and atk_bots.is_empty():
		_carrier = null
	_carrier_site = randi() % 2
	_assign_goals()
	pl.paused_input = true
	Sfx.play_ui("round_start", 0.0)
	banner_text = "ROUND %d   %s" % [round_n, "ATTACK: PLANT THE C4" if atk == "BLUE" else "DEFEND THE SITES"]
	game.hud.banner(banner_text, 3.5)


func _assign_goals() -> void:
	var i := 0
	for b in _round_bots:
		if not is_instance_valid(b) or not b.alive:
			continue
		var pts: Array = []
		if state == "PLANTED" and bomb:
			if b.team == dfn:
				pts = [bomb.global_position]
			else:
				for k in 3:
					pts.append(bomb.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
		else:
			var si: int = (_carrier_site if b.team == atk else (i % 2))
			for k in 4:
				pts.append(sites[si] + Vector3(randf_range(-4.5, 4.5), 0, randf_range(-4.5, 4.5)))
			if b.team == atk and b != _carrier and randf() < 0.5:
				pts.append(sites[1 - si] + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
		b.patrol_points = pts
		b._goal = Vector3.ZERO
		i += 1


func _set_interacting(v: bool) -> void:
	var pl: Player = game.player
	if not is_instance_valid(pl):
		return
	pl.interacting = v
	pl._tilt_view(v)
	if v and _hand_c4 == null and state == "LIVE":
		_hand_c4 = C4.new()
		pl.cam.add_child(_hand_c4)
		_hand_c4.position = Vector3(0.0, -0.32, -0.55)
		_hand_c4.rotation_degrees = Vector3(20, 0, 0)
	if not v and _hand_c4:
		_hand_c4.queue_free()
		_hand_c4 = null


func _in_site(p: Vector3) -> int:
	for i in sites.size():
		var s: Vector3 = sites[i]
		if Vector2(p.x - s.x, p.z - s.z).length() < SITE_R:
			return i
	return -1


func _plant(site: int, pos: Vector3, by_player: bool) -> void:
	bomb = C4.new()
	game.add_child(bomb)
	bomb.global_position = Vector3(pos.x, pos.y + 0.02, pos.z)
	bomb.rotation.y = randf() * TAU
	bomb.arm(FUSE_T)
	bomb.detonated.connect(_on_detonated)
	bomb_site = site
	state = "PLANTED"
	timer = FUSE_T
	_carrier = null
	Combat.noise(get_tree(), pos, 30.0, null)
	Sfx.play_ui("round_start", -4.0)
	game.hud.banner("BOMB PLANTED  //  SITE %s" % ["A", "B"][site], 3.0)
	game.hud.add_feed("C4 PLANTED AT SITE %s" % ["A", "B"][site], Color(1.0, 0.7, 0.2))
	if by_player:
		SessionState.add_credits(150)
	# defenders rush; attackers hold
	_assign_goals()
	for b in _round_bots:
		if is_instance_valid(b) and b.alive and b.team == dfn:
			b.hear(bomb.global_position, null)


func _on_detonated() -> void:
	Combat.explode(get_tree(), bomb.global_position + Vector3(0, 0.3, 0), 16.0, 260.0, null)
	bomb.visible = false
	_end_round(atk, "C4 DETONATED")


func _defused() -> void:
	bomb.defuse()
	_end_round(dfn, "C4 DEFUSED")


func _end_round(winner: String, reason: String) -> void:
	if state == "END":
		return
	state = "END"
	_set_interacting(false)
	progress = 0.0
	prompt = ""
	_round_winner = winner
	_end_t = 5.0
	wins[winner] += 1
	game.score = wins.duplicate()
	SessionState.team_score = game.score
	var you_won: bool = winner == "BLUE"
	game.hud.banner("%s   //   %s" % ["ROUND WON" if you_won else "ROUND LOST", reason], 4.0)
	if you_won:
		SessionState.add_credits(250)
	for b in _round_bots:
		if is_instance_valid(b):
			b.frozen = false if b.alive else b.frozen
	if wins[winner] >= SessionState.rounds_to_win:
		_end_match(winner)


func _end_match(winner: String) -> void:
	game.ended = true
	var won := winner == "BLUE"
	if won:
		SessionState.add_credits(600)
	SessionState.save_profile()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.player.paused_input = true
	game.hud.show_end("Победа" if won else "Поражение")


func score_text() -> String:
	var role := "ATTACK" if atk == "BLUE" else "DEFEND"
	return "BOMB DEFUSAL   ROUND %d   YOU %d : %d ENEMY   FIRST TO %d   //   %s" % [round_n, wins.BLUE, wins.RED, SessionState.rounds_to_win, role]


func player_died() -> void:
	_set_interacting(false)


func _process(delta: float) -> void:
	if game == null or game.ended:
		return
	timer -= delta
	var pl: Player = game.player
	match state:
		"FREEZE":
			if timer <= 0.0:
				state = "LIVE"
				timer = ROUND_T
				pl.paused_input = false
				for b in _round_bots:
					if is_instance_valid(b):
						b.frozen = false
				game.hud.banner("GO", 1.0)
		"LIVE":
			_check_elimination()
			if state == "LIVE" and timer <= 0.0:
				_end_round(dfn, "TIME EXPIRED")
			_bot_plant_logic(delta)
		"PLANTED":
			timer = bomb.fuse if is_instance_valid(bomb) else 0.0
			if _alive_count(dfn) == 0:
				_end_round(atk, "DEFENDERS ELIMINATED")
			_bot_defuse_logic(delta)
		"END":
			_end_t -= delta
			if _end_t <= 0.0:
				start_round()
	_player_interaction(delta)
	_think -= delta
	if _think <= 0.0:
		_think = 2.0
		if state == "LIVE":
			_assign_goals()


func _check_elimination() -> void:
	if _alive_count(dfn) == 0:
		_end_round(atk, "DEFENDERS ELIMINATED")
	elif _alive_count(atk) == 0:
		_end_round(dfn, "ATTACKERS ELIMINATED")


func _player_interaction(delta: float) -> void:
	var pl: Player = game.player
	prompt = ""
	if not pl.alive or state == "FREEZE" or state == "END":
		if progress > 0.0:
			progress = 0.0
			_set_interacting(false)
		return
	var holding := Input.is_action_pressed("interact") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not pl.busy_heal and not pl.mantling
	if state == "LIVE" and atk == "BLUE":
		var si := _in_site(pl.global_position)
		if si >= 0 and pl.is_on_floor():
			prompt = "HOLD [C] TO PLANT  //  SITE %s" % ["A", "B"][si]
			if holding:
				if progress <= 0.0:
					_set_interacting(true)
					Sfx.play_ui("c4_plant", -2.0)
				var need := 3.2 * (0.6 if SessionState.has_gear("fast_plant") else 1.0)
				progress += delta / need
				if progress >= 1.0:
					progress = 0.0
					_set_interacting(false)
					pl.carrying_bomb = false
					_plant(si, pl.global_position + pl.global_transform.basis * Vector3(0, 0, -0.9), true)
				return
	elif state == "PLANTED" and dfn == "BLUE" and is_instance_valid(bomb) and not bomb.defused:
		var d := Vector2(pl.global_position.x - bomb.global_position.x, pl.global_position.z - bomb.global_position.z).length()
		if d < 2.2:
			prompt = "HOLD [C] TO DEFUSE"
			if holding:
				if progress <= 0.0:
					_set_interacting(true)
					Sfx.play_ui("c4_defuse", -6.0)
				var need2 := 5.0 * (0.5 if SessionState.has_gear("fast_defuse") else 1.0)
				progress += delta / need2
				if progress >= 1.0:
					progress = 0.0
					_set_interacting(false)
					SessionState.add_credits(200)
					_defused()
				return
	if progress > 0.0:
		progress = maxf(0.0, progress - delta * 2.0)
	if pl.interacting:
		_set_interacting(false)


func _bot_plant_logic(delta: float) -> void:
	if atk != "RED" or _carrier == null or not is_instance_valid(_carrier) or not _carrier.alive:
		if atk == "RED" and (_carrier == null or not is_instance_valid(_carrier) or not _carrier.alive):
			# hand the bomb to another attacker
			for b in _round_bots:
				if is_instance_valid(b) and b.alive and b.team == atk:
					_carrier = b
					break
		return
	var c := _carrier
	if _plant_t > 0.0:
		_plant_t -= delta
		c.hum.crouch = 1.0
		if _plant_t <= 0.0:
			c.frozen = false
			_plant(_carrier_site, c.global_position, false)
		return
	if _in_site(c.global_position) == _carrier_site and c.state != Bot.S.ENGAGE:
		_plant_t = 3.6
		c.frozen = true
		Sfx.play_at("c4_plant", c.global_position, 0.0, 0.0, 30.0, 6.0)
	elif c.patrol_points.size() > 0 and c.state != Bot.S.ENGAGE:
		c.patrol_points = [sites[_carrier_site]]


func _bot_defuse_logic(delta: float) -> void:
	if dfn != "RED" and not (dfn == "BLUE"):
		return
	if not is_instance_valid(bomb) or bomb.defused:
		return
	if _defuser and (not is_instance_valid(_defuser) or not _defuser.alive):
		_defuser = null
		_defuse_t = 0.0
	if _defuser:
		_defuse_t -= delta
		_defuser.hum.crouch = 1.0
		if _defuse_t <= 0.0:
			_defuser.frozen = false
			_defused()
		return
	for b in _round_bots:
		if is_instance_valid(b) and b.alive and b.team == dfn and b.state != Bot.S.ENGAGE:
			if b.global_position.distance_to(bomb.global_position) < 2.0:
				# a defender bot only starts when no enemy is in sight of the bomb
				_defuser = b
				_defuse_t = 5.5
				b.frozen = true
				Sfx.play_at("c4_defuse", b.global_position, 0.0, 0.0, 30.0, 6.0)
				return
