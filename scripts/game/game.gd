extends Node3D
## Match controller: builds the map, spawns player and bots, scoring, respawns, pause, dev tools.

const BLUE_COL := Color(0.2, 0.45, 0.95)
const RED_COL := Color(0.9, 0.2, 0.15)

var map: MapBase
var player: Player
var hud: Hud
var post: ColorRect
var post_mat: ShaderMaterial
var dev: Control
var bots: Array = []
var stats := {}                # actor -> {name,team,k,d}
var mode := "TRAINING RIG"
var score := {"BLUE": 0, "RED": 0}
var limit := 20
var ended := false
var paused := false
var freeze_ai := false
var xray_all := false
var _xray_acc := 0.0
var _damage_fx := 0.0
var _flash := 0.0
var _xray_fx := 0.0
var _respawn_q: Array = []     # [time_left, team, weapon]
var _bot_names := ["ALPHA", "BRAVO", "CHARLIE", "DELTA", "ECHO", "FOXTROT", "GOLF", "HOTEL", "INDIA", "JULIET", "KILO", "LIMA"]
var _name_i := 0
var slowmo := 1.0
var bomb: BombMode = null
var menu: PauseMenu
var ui_layer: CanvasLayer
var online := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mode = SessionState.selected_mode
	online = mode.begins_with("ONLINE")
	SessionState.reset_match()
	limit = SessionState.score_limit
	if mode == "1V1 DUEL":
		limit = mini(limit, 10)
	WeaponDefs.apply_loadout({} if online else SessionState.loadout)
	_build_map()
	_build_player()
	if not online:
		player.apply_gear()
	_build_post()
	hud = Hud.new()
	add_child(hud)
	hud.setup(self, player)
	hud.fps_on = SessionState.show_fps
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 20
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)
	menu = PauseMenu.new()
	ui_layer.add_child(menu)
	menu.setup(self)
	menu.resume.connect(func(): set_paused(false))
	menu.restart.connect(restart)
	menu.leave.connect(to_lobby)
	menu.admin.connect(func(): set_paused(false); open_admin())
	var DevPanel := load("res://scripts/ui/dev_panel.gd")
	dev = DevPanel.new()
	ui_layer.add_child(dev)
	dev.setup(self)
	dev.visible = false
	_spawn_mode()
	if mode != "BOMB DEFUSAL":
		hud.banner(mode + "  //  " + map.map_name, 3.0)
	hud.add_feed("OPERATOR ONLINE", Color(0.7, 1.0, 0.7))
	Sfx.play_ui("draw", -6.0)
	_ready_connect_player()
	_start_ambience("ambience_rain" if map.rain else "ambience_hum", -14.0 if map.rain else -20.0)
	if not map.outdoors:
		pass
	elif not map.rain:
		_start_ambience("ambience_wind", -20.0)


func _start_ambience(sound: String, db: float) -> void:
	var st := Sfx.loop_stream(sound)
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.bus = "SFX"
	p.volume_db = db
	add_child(p)
	p.play()


func _build_map() -> void:
	match SessionState.selected_map:
		"WAREHOUSE": map = MapWarehouse.new()
		"URBAN BLOCK": map = MapUrban.new()
		"INDUSTRIAL YARD": map = MapYard.new()
		"VALLEY OUTPOST": map = MapValley.new()
		_: map = MapRig.new()
	map.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(map)
	map.construct()
	if not map.outdoors:
		# indoor wind/ambience handled by hum loop
		pass


func _build_player() -> void:
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	var sp: Transform3D = map.spawns["BLUE"][0]
	player.global_transform = sp
	player.yaw = sp.basis.get_euler().y
	player.team = "BLUE"
	player.died.connect(_on_player_died)
	stats[player] = {"name": SessionState.player_name, "team": "BLUE", "k": 0, "d": 0, "you": true}
	player.message.connect(func(m): pass)


func _build_post() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 10
	add_child(cl)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = Gfx.shader_mat("res://shaders/bodycam_post.gdshader")
	post.material = post_mat
	var fx := SessionState.fx_strength
	var fxd := {"barrel": 0.07, "chroma": 0.0011, "grain": 0.018, "codec": 0.04, "bloom_amt": 0.35}
	for k in fxd:
		post_mat.set_shader_parameter(k, float(fxd[k]) * fx)
	cl.add_child(post)


# ------------------------------------------------------------------ spawning
func _pick_weapon() -> String:
	var r := randf()
	match SessionState.difficulty:
		0: return ["pistol", "pistol", "carbine", "knife"].pick_random()
		1: return ["carbine", "carbine", "pistol", "shotgun"].pick_random()
		_: return ["carbine", "carbine", "carbine", "shotgun", "pistol"].pick_random()


func spawn_bot(team: String, weapon: String, at: Transform3D, frozen: bool = false, passive: bool = false) -> Bot:
	var b := Bot.new()
	b.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(b)
	b.setup(team, weapon, BLUE_COL if team == "BLUE" else RED_COL, 0 if team == "RED" else 3)
	b.global_transform = at
	b.rotation.y = at.basis.get_euler().y
	b._yaw_goal = b.rotation.y
	b.patrol_points = map.patrol.duplicate()
	b.frozen = frozen
	b.passive = passive
	b.display_name = _bot_names[_name_i % _bot_names.size()]
	_name_i += 1
	b.died.connect(_on_bot_died)
	bots.append(b)
	stats[b] = {"name": b.display_name, "team": team, "k": 0, "d": 0}
	if freeze_ai and not frozen:
		b.passive = true
	return b


func _spawn_tf(team: String) -> Transform3D:
	var arr: Array = map.spawns[team]
	var best: Transform3D = arr[randi() % arr.size()]
	# prefer the spawn furthest from any enemy
	var best_d := -1.0
	for t in arr:
		var dmin := 1e9
		for a in get_tree().get_nodes_in_group("actors"):
			if is_instance_valid(a) and a.get("alive") == true and a.get("team") != team:
				dmin = minf(dmin, (a as Node3D).global_position.distance_to(t.origin))
		dmin += randf() * 6.0
		if dmin > best_d:
			best_d = dmin
			best = t
	return best


func _spawn_mode() -> void:
	match mode:
		"ONLINE TDM", "ONLINE RIG":
			Net.attach_game(self)
		"BOMB DEFUSAL":
			bomb = BombMode.new()
			bomb.game = self
			add_child(bomb)
			bomb.begin()
		"1V1 DUEL":
			spawn_bot("RED", _pick_weapon(), _spawn_tf("RED"))
		"TEAM DEATHMATCH":
			var n := SessionState.bots_per_team
			for i in n:
				spawn_bot("RED", _pick_weapon(), map.spawns["RED"][i % map.spawns["RED"].size()])
			for i in maxi(n - 1, 0):
				spawn_bot("BLUE", _pick_weapon(), map.spawns["BLUE"][(i + 1) % map.spawns["BLUE"].size()])
		_:
			_spawn_training()


func _spawn_training() -> void:
	if map is MapRig:
		var m := map as MapRig
		for p in m.rig_targets:
			spawn_bot("RED", "carbine", Transform3D(Basis(Vector3.UP, 0.0), p), true)
		for p in m.moving_targets:
			spawn_bot("RED", "pistol", Transform3D(Basis(Vector3.UP, 0.0), p), false, true)
		return
	# other maps: free-roam training against hostile bots + a few dummies
	for i in SessionState.bots_per_team:
		spawn_bot("RED", _pick_weapon(), map.spawns["RED"][i % map.spawns["RED"].size()])
	for i in 3:
		var p: Vector3 = map.patrol[(i * 3) % map.patrol.size()]
		spawn_bot("RED", "carbine", Transform3D(Basis(Vector3.UP, randf() * TAU), p), true)


# ------------------------------------------------------------------ events
func _name_of(a: Node) -> String:
	if a == null:
		return "WORLD"
	if a is Player:
		return SessionState.player_name
	if a is Bot:
		return (a as Bot).display_name
	return "?"


func _on_bot_died(b: Bot, attacker: Node) -> void:
	var t := b.team
	if stats.has(b):
		stats[b].d += 1
	if attacker and stats.has(attacker):
		stats[attacker].k += 1
		if attacker is Player:
			SessionState.kills += 1
	var col := Color(0.6, 0.8, 1.0) if attacker is Player else Color(1, 0.7, 0.6)
	hud.add_feed("%s  >  %s" % [_name_of(attacker), b.display_name], col)
	bots.erase(b)
	if mode == "BOMB DEFUSAL":
		if attacker is Player:
			SessionState.add_credits(60)
		return
	if mode == "TEAM DEATHMATCH" or mode == "1V1 DUEL":
		var killer_team := "BLUE" if t == "RED" else "RED"
		score[killer_team] += 1
		SessionState.team_score = score
		_respawn_q.append([4.0 if mode == "TEAM DEATHMATCH" else 3.0, t, _pick_weapon()])
		_check_end()
	elif mode == "TRAINING RIG":
		var frozen := b.frozen
		var passive := b.passive
		var pos := b.global_position
		_respawn_q.append([5.0, t, "carbine" if frozen else _pick_weapon(), frozen, passive, b.global_transform])


func _on_player_died(attacker: Node) -> void:
	stats[player].d += 1
	SessionState.deaths += 1
	if attacker and stats.has(attacker):
		stats[attacker].k += 1
	hud.add_feed("%s  >  %s" % [_name_of(attacker), SessionState.player_name], Color(1.0, 0.4, 0.35))
	hud.death_text = "ELIMINATED BY %s" % _name_of(attacker) if attacker else "YOU BLED OUT"
	if mode == "BOMB DEFUSAL":
		bomb.player_died()
		return
	if online or Net.active:
		return
	if mode != "TRAINING RIG" and attacker is Bot:
		score["RED"] += 1
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_check_end()
	if not ended:
		get_tree().create_timer(3.0).timeout.connect(_respawn_player)


func _respawn_player() -> void:
	if ended or not is_instance_valid(player):
		return
	player.respawn(_spawn_tf("BLUE"))
	hud.death_text = ""
	hud.add_feed("OPERATOR RE-DEPLOYED", Color(0.7, 1.0, 0.7))


func _check_end() -> void:
	if mode == "TRAINING RIG" or ended or Net.active:
		return
	for tm in ["BLUE", "RED"]:
		if score[tm] >= limit:
			ended = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			player.paused_input = true
			hud.show_end("Победа" if tm == "BLUE" else "Поражение")
			Sfx.play_ui("ui_click")


func score_text() -> String:
	if bomb:
		return bomb.score_text()
	if Net.active and (mode == "ONLINE RIG" or mode == "TRAINING RIG"):
		return "Полигон по сети  //  игроков: %d" % maxi(Net.peers.size(), Net.names.size())
	if mode == "ONLINE TDM":
		return "ONLINE TDM   BLUE %d : %d RED   (FIRST TO %d)   //   %s" % [score.BLUE, score.RED, limit, Net.room.name]
	match mode:
		"TRAINING RIG":
			return "TRAINING  //  KILLS %d   DEATHS %d" % [SessionState.kills, SessionState.deaths]
		"1V1 DUEL":
			return "DUEL   YOU %d  :  %d  BOT   (FIRST TO %d)" % [score.BLUE, score.RED, limit]
	return "TDM   BLUE %d  :  %d  RED   (FIRST TO %d)" % [score.BLUE, score.RED, limit]


func scoreboard_rows() -> Array:
	var rows := []
	for a in stats:
		if is_instance_valid(a):
			var s: Dictionary = stats[a]
			if s.name == "BOT" and a is Bot and (a as Bot).frozen:
				continue
			if a is Bot and (a as Bot).frozen:
				continue
			rows.append(s)
	rows.sort_custom(func(x, y): return x.k > y.k)
	return rows


# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	# respawn queue
	for r in _respawn_q:
		r[0] -= delta
	var keep := []
	for r in _respawn_q:
		if r[0] <= 0.0 and not ended:
			var team: String = r[1]
			var tf: Transform3D = r[5] if r.size() > 5 else _spawn_tf(team)
			var fz: bool = r[3] if r.size() > 3 else false
			var ps: bool = r[4] if r.size() > 4 else false
			spawn_bot(team, r[2], tf, fz, ps)
		elif not ended:
			keep.append(r)
	_respawn_q = keep
	if xray_all:
		_xray_acc -= delta
		if _xray_acc <= 0.0:
			_xray_acc = 0.9
			for b in bots:
				if is_instance_valid(b) and b.alive and b.hum.xray_zone == "" or (is_instance_valid(b) and b.alive and b.hum.xray_t < 1.0):
					b.hum.show_xray("", 1.6)
	# bodycam post uniforms
	_damage_fx = maxf(0.0, _damage_fx - delta * 0.9)
	_xray_fx = maxf(0.0, _xray_fx - delta / 2.0)
	var hp_k := clampf(1.0 - player.hp / 40.0, 0.0, 1.0)
	post_mat.set_shader_parameter("damage", _damage_fx)
	post_mat.set_shader_parameter("low_health", hp_k if player.alive else 1.0)
	post_mat.set_shader_parameter("xray", clampf(_xray_fx, 0.0, 1.0) * 0.7)
	post_mat.set_shader_parameter("flash", 0.0)
	post_mat.set_shader_parameter("blur", 2.5 if player.wheel_open else (3.0 if player.busy_heal and false else 0.0))
	post_mat.set_shader_parameter("shake", clampf(player._shake, 0.0, 1.0))
	post_mat.set_shader_parameter("pulse", (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)) * hp_k)
	if Input.is_action_just_pressed("pause") and not ended:
		if dev.visible:
			close_admin()
		else:
			set_paused(not paused)
	if Input.is_action_just_pressed("dev_panel") and not paused and admin_allowed():
		if dev.visible:
			close_admin()
		else:
			open_admin()
	if Input.is_action_just_pressed("xray_toggle"):
		xray_all = not xray_all
		hud.msgs.append(["X-RAY VIEW " + ("ON" if xray_all else "OFF"), 0.0])
		if not xray_all:
			for b in bots:
				if is_instance_valid(b):
					b.hum.xray_t = 0.01


func _ready_connect_player() -> void:
	player.hurt.connect(func(z, d): _damage_fx = 1.0)
	player.xray.connect(func(z, s): _xray_fx = 1.0)


func admin_allowed() -> bool:
	return mode == "TRAINING RIG" and (not Net.active or Net.is_host)


func open_admin() -> void:
	if not admin_allowed():
		return
	dev.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.paused_input = true


func close_admin() -> void:
	dev.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.paused_input = _round_lock()


func _round_lock() -> bool:
	return bomb != null and bomb.state == "FREEZE"


func set_paused(p: bool) -> void:
	paused = p
	get_tree().paused = p and not Net.active
	player.paused_input = p or _round_lock()
	if p:
		menu.open_menu()
	else:
		menu.close_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED
	Engine.time_scale = 1.0 if not p else 1.0


func restart() -> void:
	if Net.active:
		to_lobby()
		return
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func to_lobby() -> void:
	SessionState.save_profile()
	if Net.active:
		Net.close()
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and not paused and not ended and is_instance_valid(player) and dev and not dev.visible:
		set_paused(true)
