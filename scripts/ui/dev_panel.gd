extends PanelContainer
## F2 dev panel: rig testing tools (spawns, wounds, ammo, god mode, slow-mo, x-ray).

var game: Node
var info: Label


func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(30, 150)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.05, 0.88)
	sb.border_color = Color(0.2, 0.9, 1.0, 0.7)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(12)
	add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)
	var t := Label.new()
	t.text = "TEST RIG  //  DEV PANEL"
	t.add_theme_color_override("font_color", Color(0.4, 0.95, 1.0))
	v.add_child(t)
	info = Label.new()
	v.add_child(info)
	_row(v, [["SPAWN ENEMY", func(): _spawn("RED", false, false)], ["SPAWN ALLY", func(): _spawn("BLUE", false, false)]])
	_row(v, [["SPAWN DUMMY", func(): _spawn("RED", true, false)], ["MOVING TARGET", func(): _spawn("RED", false, true)]])
	_row(v, [["KILL ALL BOTS", func(): _kill_all()], ["FREEZE AI", func(): _toggle_freeze()]])
	_row(v, [["WOUND HEAD", func(): _wound("HEAD")], ["WOUND TORSO", func(): _wound("TORSO")]])
	_row(v, [["WOUND L ARM", func(): _wound("L_ARM")], ["WOUND R ARM", func(): _wound("R_ARM")]])
	_row(v, [["WOUND L LEG", func(): _wound("L_LEG")], ["WOUND R LEG", func(): _wound("R_LEG")]])
	_row(v, [["HEAL FULL", func(): _heal()], ["REFILL ALL", func(): _refill()]])
	_row(v, [["GOD MODE", func(): game.player.god_mode = not game.player.god_mode], ["INFINITE AMMO", func(): game.player.ws.infinite_ammo = not game.player.ws.infinite_ammo]])
	_row(v, [["X-RAY ALL (F3)", func(): game.xray_all = not game.xray_all], ["INFINITE BANDAGES", func(): game.player.infinite_bandages = not game.player.infinite_bandages]])
	_row(v, [["DIFFICULTY +", func(): SessionState.difficulty = (SessionState.difficulty + 1) % 4], ["SHOW FPS", func(): game.hud.fps_on = not game.hud.fps_on]])
	var sl := HBoxContainer.new()
	var lb := Label.new()
	lb.text = "TIME SCALE"
	sl.add_child(lb)
	var hs := HSlider.new()
	hs.min_value = 0.1
	hs.max_value = 1.5
	hs.step = 0.05
	hs.value = 1.0
	hs.custom_minimum_size = Vector2(160, 20)
	hs.value_changed.connect(func(val): Engine.time_scale = val)
	sl.add_child(hs)
	v.add_child(sl)
	var hint := Label.new()
	hint.text = "F2 closes the panel"
	hint.modulate = Color(1, 1, 1, 0.5)
	v.add_child(hint)


func _row(parent: Control, items: Array) -> void:
	var h := HBoxContainer.new()
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(150, 30)
		b.pressed.connect(it[1])
		b.pressed.connect(func(): Sfx.play_ui("ui_click", -6.0))
		h.add_child(b)
	parent.add_child(h)


func _process(_d: float) -> void:
	if not visible:
		return
	var p: Player = game.player
	info.text = "HP %d   BOTS %d   GOD %s   INF AMMO %s   FREEZE %s   X-RAY %s" % [int(p.hp), game.bots.size(), p.god_mode, p.ws.infinite_ammo, game.freeze_ai, game.xray_all]


func _spawn(team: String, frozen: bool, passive: bool) -> void:
	var p: Player = game.player
	var pos := p.global_position - p.global_transform.basis.z * 9.0 + p.global_transform.basis.x * randf_range(-4, 4)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 3.0, pos + Vector3.DOWN * 6.0, 1)
	var r := space.intersect_ray(q)
	if r:
		pos = r.position
	var yaw := p.yaw + PI
	var b: Bot = game.spawn_bot(team, game._pick_weapon(), Transform3D(Basis(Vector3.UP, yaw), pos), frozen, passive)
	if frozen:
		b.weapon_id = "carbine"


func _kill_all() -> void:
	for b in game.bots.duplicate():
		if is_instance_valid(b) and b.alive:
			b.die(game.player, Vector3.FORWARD)
	game._respawn_q.clear()


func _toggle_freeze() -> void:
	game.freeze_ai = not game.freeze_ai
	for b in game.bots:
		if is_instance_valid(b) and not b.frozen:
			b.passive = game.freeze_ai
			if game.freeze_ai:
				b.state = Bot.S.PATROL


func _wound(zone: String) -> void:
	var p: Player = game.player
	var g := p.god_mode
	p.god_mode = false
	p.hp = maxf(p.hp, 45.0)
	p.apply_hit(zone, 12.0, p.global_position + Vector3.UP, Vector3.FORWARD, null, "knife")
	p.god_mode = g


func _heal() -> void:
	var p: Player = game.player
	p.hp = p.max_hp
	p.bleed.clear()
	p.wound_dmg.clear()
	p._arm_wound = 0.0
	p._limp = 0.0
	p.vm.wounded_arm = 0.0


func _refill() -> void:
	game.player.ws.refill()
	game.player.bandages = {"HEAD": 3, "TORSO": 3, "ARM": 3, "LEG": 3}
