extends Node3D
## Main menu: a 3D stage with the operator, and flat menu sections (play, servers, armory, settings).

const MAP_INFO := {
	"TRAINING RIG": {"tag": "Помещение", "desc": "Полигон: стрельбище, мишени, движущиеся цели, медпункт. Админ-панель на F2.", "col": Color(0.25, 0.32, 0.4),
		"rects": [Rect2(0.05, 0.05, 0.9, 0.9), Rect2(0.15, 0.25, 0.1, 0.3), Rect2(0.35, 0.3, 0.1, 0.25), Rect2(0.55, 0.25, 0.1, 0.3), Rect2(0.75, 0.3, 0.1, 0.25), Rect2(0.1, 0.7, 0.35, 0.2), Rect2(0.7, 0.65, 0.2, 0.25)]},
	"WAREHOUSE": {"tag": "Помещение", "desc": "Склад: стеллажи, мостик, мигающий свет и пыль в лучах.", "col": Color(0.3, 0.27, 0.2),
		"rects": [Rect2(0.04, 0.06, 0.92, 0.88), Rect2(0.12, 0.18, 0.7, 0.07), Rect2(0.12, 0.34, 0.7, 0.07), Rect2(0.12, 0.5, 0.7, 0.07), Rect2(0.12, 0.66, 0.7, 0.07), Rect2(0.88, 0.1, 0.05, 0.8)]},
	"URBAN BLOCK": {"tag": "Улица, дождь, сумерки", "desc": "Улицы, дома, машины и неон. Мокрый асфальт отражает свет.", "col": Color(0.22, 0.26, 0.36),
		"rects": [Rect2(0.04, 0.05, 0.28, 0.28), Rect2(0.68, 0.05, 0.28, 0.25), Rect2(0.04, 0.67, 0.26, 0.28), Rect2(0.7, 0.67, 0.26, 0.28), Rect2(0.04, 0.42, 0.18, 0.16), Rect2(0.78, 0.42, 0.18, 0.16)]},
	"INDUSTRIAL YARD": {"tag": "Улица, закат", "desc": "Промзона: лабиринт контейнеров, цистерны, кран и пар под низким солнцем.", "col": Color(0.4, 0.27, 0.18),
		"rects": [Rect2(0.08, 0.1, 0.12, 0.1), Rect2(0.28, 0.1, 0.1, 0.12), Rect2(0.62, 0.1, 0.12, 0.1), Rect2(0.8, 0.2, 0.1, 0.12), Rect2(0.08, 0.7, 0.12, 0.1), Rect2(0.3, 0.8, 0.1, 0.1), Rect2(0.62, 0.78, 0.12, 0.1), Rect2(0.8, 0.66, 0.1, 0.12), Rect2(0.42, 0.4, 0.14, 0.2), Rect2(0.2, 0.42, 0.1, 0.1)]},
	"VALLEY OUTPOST": {"tag": "Улица, день", "desc": "Сосновая долина: домики, вышка, окопы и длинные директрисы. Две точки закладки, A и B.", "col": Color(0.22, 0.34, 0.2),
		"rects": [Rect2(0.1, 0.1, 0.16, 0.14), Rect2(0.7, 0.55, 0.16, 0.14), Rect2(0.45, 0.06, 0.08, 0.1), Rect2(0.12, 0.7, 0.2, 0.05), Rect2(0.62, 0.8, 0.22, 0.05), Rect2(0.3, 0.4, 0.4, 0.04)]},
}
const MODE_INFO := {
	"TRAINING RIG": "Свободная практика: мишени, манекены, админ-панель (F2), без ограничений.",
	"1V1 DUEL": "Вы против одного бота. Играют до 10 убийств.",
	"BOMB DEFUSAL": "Нападающие закладывают C4 на точку A или B, защитники мешают. Закладка и разминирование - удержание C. Играют до заданного числа раундов.",
	"TEAM DEATHMATCH": "Синие против красных, боты с обеих сторон. Побеждает команда, первой набравшая лимит убийств.",
}
const SECTIONS := [["play", "Играть"], ["servers", "Сервера"], ["armory", "Арсенал"], ["settings", "Настройки"]]

var ui: Control
var human: Humanoid
var cam: Camera3D
var pivot: Node3D
var t := 0.0
var drag := false
var yaw_vel := 0.0
var section := "play"
var nav_buttons := {}
var body: VBoxContainer
var footer: HBoxContainer
var head_label: Label
var credits_label: Label
var shop_cat := "PRIMARY"
var net_status: Label
var f_name: LineEdit
var f_addr: LineEdit
var f_port: LineEdit
var f_pass: LineEdit
var f_srv: LineEdit
var _start_btn: Button


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	get_tree().paused = false
	_build_scene()
	_build_ui()
	if not Net.status.is_connected(_on_net_status):
		Net.status.connect(_on_net_status)
	if not Net.accepted.is_connected(_on_net_accepted):
		Net.accepted.connect(_on_net_accepted)
	var st := Sfx.loop_stream("ambience_hum")
	if st:
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "SFX"
		p.volume_db = -24.0
		add_child(p)
		p.play()


func _exit_tree() -> void:
	if Net.status.is_connected(_on_net_status):
		Net.status.disconnect(_on_net_status)
	if Net.accepted.is_connected(_on_net_accepted):
		Net.accepted.disconnect(_on_net_accepted)


func _build_scene() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.24, 0.3)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.1, 0.14)
	env.fog_density = 0.035
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# stage
	var floor_mat := Gfx.pbr("diamond_plate", 1.5, Color(0.55, 0.58, 0.62), 0.9, 0.55, 1.0)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.7
	cm.height = 0.2
	cm.radial_segments = 48
	disc.mesh = cm
	disc.material_override = floor_mat
	disc.position.y = -0.1
	add_child(disc)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.58
	tm.outer_radius = 1.66
	tm.rings = 48
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = Gfx.flat(Color(1.0, 0.8, 0.25), 0.0, 0.3, Color(1.0, 0.75, 0.2), 3.0)
	ring.scale = Vector3(1, 0.3, 1)
	add_child(ring)
	var big := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	big.mesh = pm
	big.material_override = Gfx.pbr("concrete", 3.0, Color(0.25, 0.27, 0.3), 0.3, 0.45, 1.0, true)
	big.position.y = -0.21
	add_child(big)
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(14, 6, 0.4)
	back.mesh = bm
	back.material_override = Gfx.pbr("brick", 2.0, Color(0.38, 0.32, 0.3))
	back.position = Vector3(0, 2.8, -4.5)
	add_child(back)
	# lights
	var key := SpotLight3D.new()
	key.position = Vector3(2.6, 3.6, 2.4)
	key.look_at_from_position(key.position, Vector3(0, 1.0, 0))
	key.light_energy = 28.0
	key.spot_range = 12.0
	key.spot_angle = 30.0
	key.light_color = Color(1.0, 0.9, 0.78)
	key.shadow_enabled = true
	add_child(key)
	var rim := SpotLight3D.new()
	rim.position = Vector3(-2.6, 2.6, -2.8)
	rim.look_at_from_position(rim.position, Vector3(0, 1.2, 0))
	rim.light_energy = 40.0
	rim.spot_range = 12.0
	rim.spot_angle = 35.0
	rim.light_color = Color(0.35, 0.65, 1.0)
	add_child(rim)
	var rim2 := SpotLight3D.new()
	rim2.position = Vector3(2.8, 2.2, -2.4)
	rim2.look_at_from_position(rim2.position, Vector3(0, 1.2, 0))
	rim2.light_energy = 25.0
	rim2.spot_range = 12.0
	rim2.spot_angle = 35.0
	rim2.light_color = Color(1.0, 0.45, 0.25)
	add_child(rim2)
	var flick := MicroAnim.new()
	flick.mode = MicroAnim.Mode.FLICKER
	flick.light = rim2
	flick.base_energy = 25.0
	add_child(flick)
	var ground_glow := OmniLight3D.new()
	ground_glow.position = Vector3(0, 0.3, 0)
	ground_glow.light_color = Color(1.0, 0.75, 0.3)
	ground_glow.light_energy = 1.2
	ground_glow.omni_range = 4.0
	add_child(ground_glow)
	# floating dust
	var dust := CPUParticles3D.new()
	dust.amount = 160
	dust.lifetime = 12.0
	dust.preprocess = 12.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.5, 2.0, 3.0)
	dust.position = Vector3(0, 1.8, 0)
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.1
	dust.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = Vector2(0.015, 0.015)
	dust.mesh = q
	var dm := FX._particle_mat("fire").duplicate() as StandardMaterial3D
	dm.albedo_color = Color(1, 0.95, 0.85, 0.5)
	dust.material_override = dm
	add_child(dust)
	# character
	pivot = Node3D.new()
	add_child(pivot)
	human = Humanoid.new()
	human.is_display = true
	pivot.add_child(human)
	human.build(Color(0.2, 0.45, 0.95), 3)
	human.equip(WeaponDefs.DEFS[0].id)
	pivot.rotation.y = PI + deg_to_rad(-25)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(0.0, 1.35, 4.4)
	add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0))
	cam.h_offset = -1.25
	cam.current = true



# ------------------------------------------------------------------ preview of the map
class MapPreview extends Control:
	var info: Dictionary

	func _init(i: Dictionary) -> void:
		info = i
		custom_minimum_size = Vector2(340, 200)

	func _draw() -> void:
		var base: Color = info.col
		draw_rect(Rect2(Vector2.ZERO, size), base.darkened(0.5))
		for rc in info.rects:
			var rr := Rect2(rc.position * size, rc.size * size)
			draw_rect(rr, base.lightened(0.2))
		draw_rect(Rect2(Vector2.ZERO, size), UIKit.LINE, false, 1.0)


# ------------------------------------------------------------------ UI shell
func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.theme = UIKit.make_theme()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(ui)
	# navigation (left column)
	var nav := VBoxContainer.new()
	nav.position = Vector2(48, 48)
	nav.custom_minimum_size = Vector2(210, 0)
	nav.add_theme_constant_override("separation", 4)
	ui.add_child(nav)
	var title := UIKit.label("Arviner", 40)
	nav.add_child(title)
	nav.add_child(UIKit.caption("Шутер от первого лица с нагрудной камерой"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	nav.add_child(gap)
	for s in SECTIONS:
		var key: String = s[0]
		var b := UIKit.button(s[1], func(): _show_section(key))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nav.add_child(b)
		nav_buttons[key] = b
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 8)
	nav.add_child(gap2)
	nav.add_child(UIKit.button("Выход", func(): get_tree().quit()))
	credits_label = UIKit.label("", UIKit.S_BODY, UIKit.ACCENT)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_top", 16)
	cm.add_child(credits_label)
	nav.add_child(cm)
	var asset_credit := UIKit.caption("Powered by Poly Haven")
	asset_credit.add_theme_font_size_override("font_size", 11)
	asset_credit.add_theme_color_override("font_color", UIKit.MUTED)
	nav.add_child(asset_credit)
	# content panel
	var pnl := UIKit.panel()
	pnl.anchor_left = 0.0
	pnl.anchor_right = 0.0
	pnl.anchor_top = 0.0
	pnl.anchor_bottom = 1.0
	pnl.offset_left = 288.0
	pnl.offset_right = 1008.0
	pnl.offset_top = 48.0
	pnl.offset_bottom = -48.0
	ui.add_child(pnl)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	pnl.add_child(col)
	head_label = UIKit.label("", UIKit.S_TITLE)
	col.add_child(head_label)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	sc.add_child(body)
	footer = HBoxContainer.new()
	col.add_child(footer)
	var hint := UIKit.caption("Потяните мышью, чтобы повернуть оператора")
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -420.0
	hint.offset_top = -48.0
	hint.offset_right = -48.0
	hint.offset_bottom = -24.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui.add_child(hint)
	_equip_preview_from_loadout()
	_show_section("play")


func _show_section(key: String) -> void:
	section = key
	for k in nav_buttons:
		var b: Button = nav_buttons[k]
		var sel: bool = k == key
		var n := UIKit.box(UIKit.SURFACE_HI if sel else Color(0, 0, 0, 0), UIKit.ACCENT, 0, 16, 10)
		n.border_width_left = 3 if sel else 0
		b.add_theme_stylebox_override("normal", n)
		b.add_theme_stylebox_override("focus", n)
		b.add_theme_stylebox_override("hover", UIKit.box(UIKit.SURFACE_HI, UIKit.ACCENT, 0, 16, 10))
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	for c in footer.get_children():
		footer.remove_child(c)
		c.queue_free()
	_start_btn = null
	credits_label.text = "Кредиты: %d" % SessionState.credits
	match key:
		"play": _section_play()
		"servers": _section_servers()
		"armory": _section_armory()
		"settings": _section_settings()


func _equip_preview_from_loadout() -> void:
	var it := Shop.item(SessionState.loadout.get("PRIMARY", "carbine"))
	human.equip(it.get("base", "carbine"), it.get("variant", ""))


# ------------------------------------------------------------------ play
func _section_play() -> void:
	head_label.text = "Играть"
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	body.add_child(cols)
	var maps := VBoxContainer.new()
	maps.custom_minimum_size = Vector2(250, 0)
	maps.add_theme_constant_override("separation", 2)
	maps.add_child(UIKit.caption("Карта"))
	for m in SessionState.MAPS:
		var mm: String = m
		maps.add_child(UIKit.choice(UIKit.MAP_RU[mm], mm == SessionState.selected_map, func(): SessionState.selected_map = mm; _show_section("play")))
	cols.add_child(maps)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mi: Dictionary = MAP_INFO[SessionState.selected_map]
	info.add_child(MapPreview.new(mi))
	info.add_child(UIKit.label(mi.tag, UIKit.S_BODY, UIKit.MUTED))
	var d := UIKit.label(mi.desc)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(340, 0)
	info.add_child(d)
	cols.add_child(info)
	body.add_child(UIKit.rule())
	var modes := VBoxContainer.new()
	modes.add_theme_constant_override("separation", 2)
	modes.add_child(UIKit.caption("Режим"))
	for m in SessionState.MODES:
		var mm: String = m
		modes.add_child(UIKit.choice(UIKit.MODE_RU[mm], mm == SessionState.selected_mode, func(): SessionState.selected_mode = mm; _show_section("play")))
	body.add_child(modes)
	var md := UIKit.caption(MODE_INFO[SessionState.selected_mode])
	md.add_theme_font_size_override("font_size", UIKit.S_BODY)
	body.add_child(md)
	body.add_child(UIKit.rule())
	if SessionState.selected_mode != "TRAINING RIG":
		body.add_child(_row("Боты в команде", UIKit.stepper(
			func(): return str(SessionState.bots_per_team),
			func(): SessionState.bots_per_team = maxi(1, SessionState.bots_per_team - 1),
			func(): SessionState.bots_per_team = mini(8, SessionState.bots_per_team + 1))))
		body.add_child(_row("Сложность ботов", UIKit.stepper(
			func(): return SessionState.DIFFICULTIES[SessionState.difficulty],
			func(): SessionState.difficulty = (SessionState.difficulty + 3) % 4,
			func(): SessionState.difficulty = (SessionState.difficulty + 1) % 4)))
	if SessionState.selected_mode == "BOMB DEFUSAL":
		body.add_child(_row("Ваша сторона", UIKit.stepper(
			func(): return "Нападение" if SessionState.player_side == "ATTACK" else "Защита",
			func(): SessionState.player_side = "DEFEND" if SessionState.player_side == "ATTACK" else "ATTACK",
			func(): SessionState.player_side = "DEFEND" if SessionState.player_side == "ATTACK" else "ATTACK")))
		body.add_child(_row("Раундов до победы", UIKit.stepper(
			func(): return str(SessionState.rounds_to_win),
			func(): SessionState.rounds_to_win = maxi(1, SessionState.rounds_to_win - 1),
			func(): SessionState.rounds_to_win = mini(10, SessionState.rounds_to_win + 1))))
	if SessionState.selected_mode == "TRAINING RIG":
		body.add_child(UIKit.caption("На полигоне Esc открывает меню с админ-панелью и кнопкой «Открыть для сети»."))
	_start_btn = UIKit.button("Играть", _start, true)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_start_btn)


func _row(text: String, ctl: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := UIKit.label(text)
	l.custom_minimum_size = Vector2(250, 0)
	h.add_child(l)
	h.add_child(ctl)
	return h


func _start() -> void:
	Sfx.play_ui("ui_click")
	SessionState.save_profile()
	get_tree().change_scene_to_file("res://scenes/game.tscn")


# ------------------------------------------------------------------ servers
func _line(text: String, placeholder: String = "", secret: bool = false) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = placeholder
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 40)
	return e


func _section_servers() -> void:
	head_label.text = "Сервера"
	body.add_child(UIKit.caption("Прямое подключение по адресу. Трафик шифруется. Хосту нужно открыть UDP-порт на роутере. Хост сам является сервером и играет."))
	f_name = _line(SessionState.player_name, "Позывной")
	body.add_child(UIKit.field("Ваш позывной", f_name))
	body.add_child(UIKit.rule())
	body.add_child(UIKit.heading("Подключиться"))
	if SessionState.servers.is_empty():
		body.add_child(UIKit.caption("Сохранённых серверов пока нет."))
	for i in SessionState.servers.size():
		var sv: Dictionary = SessionState.servers[i]
		var h := HBoxContainer.new()
		var l := UIKit.label("%s   %s:%d" % [sv.name, sv.addr, sv.port])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var idx := i
		h.add_child(UIKit.button("Подключиться", func(): _join_to(SessionState.servers[idx].addr, SessionState.servers[idx].port)))
		h.add_child(UIKit.button("Удалить", func(): SessionState.servers.remove_at(idx); SessionState.save_profile(); _show_section("servers")))
		body.add_child(h)
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 8)
	f_addr = _line("", "Адрес, например 192.168.0.10")
	f_addr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_port = _line("27015", "Порт")
	f_port.custom_minimum_size = Vector2(110, 40)
	g.add_child(f_addr)
	g.add_child(f_port)
	body.add_child(g)
	f_pass = _line("", "Пароль комнаты (если есть)", true)
	body.add_child(f_pass)
	f_srv = _line("", "Название для списка (необязательно)")
	body.add_child(f_srv)
	var hb := HBoxContainer.new()
	hb.add_child(UIKit.button("Подключиться", func(): _join_to(f_addr.text.strip_edges(), _port()), true))
	hb.add_child(UIKit.button("Сохранить в список", _save_server))
	body.add_child(hb)
	body.add_child(UIKit.rule())
	body.add_child(UIKit.heading("Создать комнату"))
	body.add_child(UIKit.caption("Командный бой на карте «%s». Пароль берётся из поля выше. Карту выберите в разделе «Играть». Полигон открывается для сети из меню Esc внутри полигона." % UIKit.MAP_RU[_room_map()]))
	body.add_child(UIKit.button("Создать комнату", _do_host))
	net_status = UIKit.label("", UIKit.S_BODY, UIKit.ACCENT)
	net_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(net_status)


func _room_map() -> String:
	return SessionState.selected_map if SessionState.selected_map != "TRAINING RIG" else "VALLEY OUTPOST"


func _port() -> int:
	return clampi(int(f_port.text), 1024, 65535)


func _apply_name() -> void:
	SessionState.player_name = Net._clean_name(f_name.text)
	SessionState.save_profile()


func _save_server() -> void:
	var a := f_addr.text.strip_edges()
	if a == "":
		return
	var nm := f_srv.text.strip_edges()
	SessionState.servers.append({"name": nm if nm != "" else a, "addr": a, "port": _port()})
	SessionState.save_profile()
	_show_section("servers")


func _do_host() -> void:
	_apply_name()
	var err := Net.host(_port(), SessionState.player_name, f_pass.text, _room_map())
	if err != OK:
		net_status.text = "Не удалось создать комнату (код %d). Возможно, порт занят." % err
		return
	SessionState.selected_map = Net.room.map
	SessionState.selected_mode = "ONLINE TDM"
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _join_to(addr: String, port: int) -> void:
	_apply_name()
	if addr == "":
		net_status.text = "Введите адрес сервера."
		return
	var err := Net.join(addr, port, SessionState.player_name, f_pass.text)
	if err != OK:
		net_status.text = "Не удалось начать подключение (код %d)." % err


func _on_net_status(s: String) -> void:
	if is_instance_valid(net_status):
		net_status.text = {"CONNECTING...": "Подключение...", "JOINED": "Подключено", "CONNECTION FAILED": "Не удалось подключиться. Проверьте адрес, порт и сеть.",
			"REJECTED: WRONG PASSWORD": "Неверный пароль. Подождите около 15 секунд и попробуйте снова.", "REJECTED: ROOM FULL": "Комната заполнена.",
			"REJECTED: VERSION MISMATCH": "Версии игры не совпадают."}.get(s, s)


func _on_net_accepted() -> void:
	SessionState.selected_map = Net.room.map
	SessionState.selected_mode = Net.room.mode
	get_tree().change_scene_to_file("res://scenes/game.tscn")


# ------------------------------------------------------------------ armory
const CATS := [["PRIMARY", "Основное"], ["SIDEARM", "Пистолеты"], ["HEAVY", "Дробовики"], ["MELEE", "Ближний бой"], ["GEAR", "Снаряжение"]]


func _section_armory() -> void:
	head_label.text = "Арсенал"
	var tabs := HBoxContainer.new()
	for c in CATS:
		var key: String = c[0]
		tabs.add_child(UIKit.choice(c[1], key == shop_cat, func(): shop_cat = key; _show_section("armory")))
	body.add_child(tabs)
	for it in Shop.in_category(shop_cat):
		body.add_child(_shop_row(it))
		body.add_child(UIKit.rule())


func _shop_row(it: Dictionary) -> Control:
	var owned: bool = SessionState.owned.has(it.id) or it.price == 0
	var is_gear: bool = it.cat == "GEAR"
	var equipped: bool = SessionState.gear.has(it.id) if is_gear else SessionState.loadout.get(it.cat, "") == it.id
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	info.add_child(UIKit.label(it.name, UIKit.S_BODY, UIKit.ACCENT if equipped else UIKit.TEXT))
	var ds := UIKit.caption(it.desc)
	info.add_child(ds)
	var st := _stat_line(it)
	if st != "":
		info.add_child(UIKit.label(st, UIKit.S_SMALL, UIKit.TEXT))
	h.add_child(info)
	var acts := VBoxContainer.new()
	acts.custom_minimum_size = Vector2(150, 0)
	if not owned:
		var b := UIKit.button("Купить за %d" % it.price, func(): _buy(it))
		b.disabled = SessionState.credits < it.price
		acts.add_child(b)
	elif is_gear:
		acts.add_child(UIKit.button("Снять" if equipped else "Взять", func(): _equip(it)))
	else:
		var b := UIKit.button("Выбрано" if equipped else "Выбрать", func(): _equip(it))
		b.disabled = equipped
		acts.add_child(b)
	if not is_gear:
		acts.add_child(UIKit.button("Посмотреть", func(): _preview(it)))
	h.add_child(acts)
	return h


func _stat_line(it: Dictionary) -> String:
	var base: Dictionary = {}
	for d in (WeaponDefs._base if not WeaponDefs._base.is_empty() else WeaponDefs.DEFS):
		if d.id == it.get("base", ""):
			base = d
	if base.is_empty():
		return ""
	var st: Dictionary = it.get("stats", {})
	var dmg: float = st.get("damage", base.get("damage", 0))
	var iv: float = st.get("interval", base.get("interval", 0.1))
	if base.get("type", "gun") == "melee":
		return "Урон %d   В спину %d   %.1f уд/с" % [dmg, st.get("back_damage", base.get("back_damage", 0)), 1.0 / iv]
	var pel: int = st.get("pellets", base.get("pellets", 1))
	var dtxt := ("%d x%d" % [dmg, pel]) if pel > 1 else str(int(dmg))
	return "Урон %s   Магазин %d   %d выстр/мин   Дальность %d м" % [dtxt, st.get("mag", base.mag), int(60.0 / iv), st.get("range", base.get("range", 0))]


func _buy(it: Dictionary) -> void:
	if SessionState.credits < it.price:
		return
	SessionState.credits -= it.price
	SessionState.owned.append(it.id)
	SessionState.save_profile()
	Sfx.play_ui("draw", -4.0)
	_equip(it)


func _equip(it: Dictionary) -> void:
	if it.cat == "GEAR":
		if SessionState.gear.has(it.id):
			SessionState.gear.erase(it.id)
		else:
			SessionState.gear.append(it.id)
	else:
		SessionState.loadout[it.cat] = it.id
		_preview(it)
	SessionState.save_profile()
	Sfx.play_ui("ui_click")
	_show_section("armory")


func _preview(it: Dictionary) -> void:
	if it.has("base"):
		human.equip(it.base, it.get("variant", ""))
		Sfx.play_ui("draw", -8.0)


# ------------------------------------------------------------------ settings
func _section_settings() -> void:
	head_label.text = "Настройки"
	body.add_child(SettingsPanel.new())


# ------------------------------------------------------------------ stage input
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		drag = e.pressed
	elif e is InputEventMouseMotion and drag:
		yaw_vel += e.relative.x * 0.01
	elif e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER) and section == "play" and is_instance_valid(_start_btn):
		_start()


func _process(delta: float) -> void:
	t += delta
	yaw_vel = lerpf(yaw_vel, 0.0, delta * 3.0)
	pivot.rotation.y += (yaw_vel * 2.0 + 0.12 * (0.0 if drag else 1.0)) * delta
	cam.position.x = sin(t * 0.25) * 0.25
	cam.position.y = 1.35 + sin(t * 0.18) * 0.05
	cam.look_at(Vector3(0, 1.0, 0))
