extends PanelContainer
## Admin panel for the training rig (F2 or Esc menu): spawns, wounds, weapons for everyone, cheats.
## When the rig is open to the network, weapons and heals can be sent to individual players.

const TABS := [["scene", "Сцена"], ["weapons", "Оружие"], ["players", "Игроки"], ["options", "Параметры"]]

var game: Node
var tab := "scene"
var body: VBoxContainer
var info: Label
var tab_row: HBoxContainer
var target := 0            # 0 = me, -1 = every player, otherwise a peer id
var _acc := 0.0


func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UIKit.make_theme()
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 1.0
	offset_left = -600.0
	offset_right = -32.0
	offset_top = 32.0
	offset_bottom = -32.0
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var hd := HBoxContainer.new()
	var t := UIKit.label("Админ-панель", UIKit.S_HEAD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hd.add_child(t)
	hd.add_child(UIKit.button("Закрыть", func(): game.close_admin()))
	v.add_child(hd)
	info = UIKit.caption("")
	v.add_child(info)
	tab_row = HBoxContainer.new()
	v.add_child(tab_row)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	sc.add_child(body)
	_show(tab)


func open() -> void:
	visible = true
	_show(tab)


func _show(key: String) -> void:
	tab = key
	for c in tab_row.get_children():
		tab_row.remove_child(c)
		c.queue_free()
	for tb in TABS:
		var k: String = tb[0]
		tab_row.add_child(UIKit.choice(tb[1], k == tab, func(): _show(k)))
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	match tab:
		"scene": _tab_scene()
		"weapons": _tab_weapons()
		"players": _tab_players()
		"options": _tab_options()


func _grid(parent: Control, items: Array) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for it in items:
		var b := UIKit.button(it[0], it[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)
	parent.add_child(g)


func _tab_scene() -> void:
	body.add_child(UIKit.caption("Боты и мишени"))
	_grid(body, [["Враг", func(): _spawn("RED", false, false)], ["Союзник", func(): _spawn("BLUE", false, false)],
		["Манекен", func(): _spawn("RED", true, false)], ["Движущаяся мишень", func(): _spawn("RED", false, true)],
		["Убрать всех ботов", func(): _kill_all()], ["Заморозить ИИ", func(): _toggle_freeze()]])
	body.add_child(UIKit.rule())
	body.add_child(UIKit.caption("Ранения"))
	_grid(body, [["Голова", func(): _wound("HEAD")], ["Торс", func(): _wound("TORSO")],
		["Левая рука", func(): _wound("L_ARM")], ["Правая рука", func(): _wound("R_ARM")],
		["Левая нога", func(): _wound("L_LEG")], ["Правая нога", func(): _wound("R_LEG")],
		["Вылечить", func(): _heal()], ["Пополнить всё", func(): _refill()]])


func _tab_weapons() -> void:
	body.add_child(UIKit.caption("Кому выдавать"))
	var opt := OptionButton.new()
	opt.add_item("Мне", 0)
	if Net.active and Net.is_host:
		opt.add_item("Всем игрокам", 1)
		for id in Net.peers:
			if id != 1:
				opt.add_item(Net.peers[id].name, 100 + id)
	var cur := 0
	for i in opt.item_count:
		var iid := opt.get_item_id(i)
		if (target == 0 and iid == 0) or (target == -1 and iid == 1) or (target > 1 and iid == 100 + target):
			cur = i
	opt.select(cur)
	opt.item_selected.connect(func(ix):
		var iid := opt.get_item_id(ix)
		target = 0 if iid == 0 else (-1 if iid == 1 else iid - 100))
	body.add_child(opt)
	body.add_child(UIKit.rule())
	for it in Shop.ITEMS:
		if it.cat == "GEAR":
			continue
		var h := HBoxContainer.new()
		var l := UIKit.label(it.name)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UIKit.button("Выдать", func(): _give(it.id)))
		body.add_child(h)
	body.add_child(UIKit.rule())
	body.add_child(UIKit.button("Выдать всё оружие мне", func(): _give_all_me()))
	body.add_child(UIKit.caption("В слот попадает последнее выданное оружие этого типа. Выбирайте слоты клавишами 1-5."))


func _tab_players() -> void:
	if not (Net.active and Net.is_host):
		body.add_child(UIKit.caption("Сервер не открыт. Нажмите Esc и выберите «Открыть для сети»."))
		return
	var n := 0
	for id in Net.peers:
		if id == 1:
			continue
		n += 1
		var p: Dictionary = Net.peers[id]
		var l := UIKit.label("%s   (убийств %d, смертей %d)" % [p.name, p.k, p.d])
		body.add_child(l)
		var pid: int = id
		var h := HBoxContainer.new()
		h.add_child(UIKit.button("Вылечить", func(): Net.admin_heal(pid)))
		h.add_child(UIKit.button("Выдать выбранное", func(): target = pid; _show("weapons")))
		h.add_child(UIKit.button("Выгнать", func(): Net.admin_kick(pid); _show("players")))
		body.add_child(h)
		body.add_child(UIKit.rule())
	if n == 0:
		body.add_child(UIKit.caption("Других игроков пока нет."))
	body.add_child(UIKit.button("Обновить список", func(): _show("players")))


func _tab_options() -> void:
	var p: Player = game.player
	body.add_child(UIKit.check("Бессмертие", p.god_mode, func(on): p.god_mode = on))
	body.add_child(UIKit.check("Бесконечные патроны", p.ws.infinite_ammo, func(on): p.ws.infinite_ammo = on))
	body.add_child(UIKit.check("Без задержки между выстрелами и перезарядки", p.ws.no_cd, func(on): _set_nocd(on)))
	body.add_child(UIKit.check("Бесконечные бинты", p.infinite_bandages, func(on): p.infinite_bandages = on))
	body.add_child(UIKit.check("Бронепластины (-20% урона)", p.armor_mult < 1.0, func(on): p.armor_mult = 0.8 if on else 1.0))
	body.add_child(UIKit.check("Рентген всех (F3)", game.xray_all, func(on): game.xray_all = on))
	body.add_child(UIKit.check("Показывать FPS", game.hud.fps_on, func(on): game.hud.fps_on = on))
	body.add_child(UIKit.rule())
	body.add_child(UIKit.stepper(
		func(): return "Сложность: " + SessionState.DIFFICULTIES[SessionState.difficulty],
		func(): SessionState.difficulty = (SessionState.difficulty + 3) % 4,
		func(): SessionState.difficulty = (SessionState.difficulty + 1) % 4))
	body.add_child(UIKit.slider_row("Скорость времени", 0.1, 1.5, Engine.time_scale, func(val): Engine.time_scale = val, "%.2f"))
	if Net.active:
		body.add_child(UIKit.caption("Пока открыт сервер, меняйте скорость времени осторожно: она влияет на вашу симуляцию."))


func _give_all_me() -> void:
	for it in Shop.ITEMS:
		if it.cat != "GEAR":
			game.player.ws.give(it.id)


func _set_nocd(on: bool) -> void:
	game.player.ws.no_cd = on
	if Net.active and Net.is_host:
		Net.admin_nocd(on)


func _give(item_id: String) -> void:
	if target == 0 or not Net.active:
		game.player.ws.give(item_id)
	elif target == -1:
		game.player.ws.give(item_id)
		for id in Net.peers:
			if id != 1:
				Net.admin_give(id, item_id)
	else:
		Net.admin_give(target, item_id)
	Sfx.play_ui("draw", -8.0)


func _process(delta: float) -> void:
	if not visible:
		return
	_acc += delta
	if _acc < 0.25:
		return
	_acc = 0.0
	var p: Player = game.player
	var net_txt := ""
	if Net.active:
		net_txt = "   Сервер: %d игр." % Net.peers.size() if Net.is_host else "   Подключено к серверу"
	info.text = "Здоровье %d   Боты %d%s" % [int(p.hp), game.bots.size(), net_txt]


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
