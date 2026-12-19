extends Node3D
## 3D lobby: turntable operator with selectable weapon, map cards, mode/difficulty selection.

const MAP_INFO := {
	"TRAINING RIG": {"tag": "INDOOR  //  TEST HALL", "desc": "Firing lanes, dummies, moving targets, medical corner. Full dev panel.", "col": Color(0.25, 0.32, 0.4),
		"rects": [Rect2(0.05, 0.05, 0.9, 0.9), Rect2(0.15, 0.25, 0.1, 0.3), Rect2(0.35, 0.3, 0.1, 0.25), Rect2(0.55, 0.25, 0.1, 0.3), Rect2(0.75, 0.3, 0.1, 0.25), Rect2(0.1, 0.7, 0.35, 0.2), Rect2(0.7, 0.65, 0.2, 0.25)]},
	"WAREHOUSE": {"tag": "INDOOR  //  CLOSE QUARTERS", "desc": "Shelving aisles, catwalk, flickering light and dust shafts.", "col": Color(0.3, 0.27, 0.2),
		"rects": [Rect2(0.04, 0.06, 0.92, 0.88), Rect2(0.12, 0.18, 0.7, 0.07), Rect2(0.12, 0.34, 0.7, 0.07), Rect2(0.12, 0.5, 0.7, 0.07), Rect2(0.12, 0.66, 0.7, 0.07), Rect2(0.88, 0.1, 0.05, 0.8)]},
	"URBAN BLOCK": {"tag": "OUTDOOR  //  RAIN, DUSK", "desc": "Streets, buildings, cars and neon. Wet asphalt reflects everything.", "col": Color(0.22, 0.26, 0.36),
		"rects": [Rect2(0.04, 0.05, 0.28, 0.28), Rect2(0.68, 0.05, 0.28, 0.25), Rect2(0.04, 0.67, 0.26, 0.28), Rect2(0.7, 0.67, 0.26, 0.28), Rect2(0.04, 0.42, 0.18, 0.16), Rect2(0.78, 0.42, 0.18, 0.16)]},
	"INDUSTRIAL YARD": {"tag": "OUTDOOR  //  SUNSET", "desc": "Container maze, tanks, a crane and steam under a low sun.", "col": Color(0.4, 0.27, 0.18),
		"rects": [Rect2(0.08, 0.1, 0.12, 0.1), Rect2(0.28, 0.1, 0.1, 0.12), Rect2(0.62, 0.1, 0.12, 0.1), Rect2(0.8, 0.2, 0.1, 0.12), Rect2(0.08, 0.7, 0.12, 0.1), Rect2(0.3, 0.8, 0.1, 0.1), Rect2(0.62, 0.78, 0.12, 0.1), Rect2(0.8, 0.66, 0.1, 0.12), Rect2(0.42, 0.4, 0.14, 0.2), Rect2(0.2, 0.42, 0.1, 0.1)]},
}
const MODE_INFO := {
	"TRAINING RIG": "Free practice. Dummies, moving targets, dev panel (F2), no limits.",
	"1V1 DUEL": "You against a single bot. First to 10 eliminations.",
	"TEAM DEATHMATCH": "Blue against Red with bots on both sides. First team to the score limit wins.",
}

var ui: Control
var human: Humanoid
var cam: Camera3D
var pivot: Node3D
var t := 0.0
var wpn_idx := 0
var wpn_label: Label
var map_cards: Array = []
var mode_btns: Array = []
var mode_desc: Label
var map_desc: Label
var bots_label: Label
var diff_label: Label
var drag := false
var yaw_vel := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.time_scale = 1.0
	get_tree().paused = false
	_build_scene()
	_build_ui()
	var st := Sfx.loop_stream("ambience_hum")
	if st:
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "SFX"
		p.volume_db = -24.0
		add_child(p)
		p.play()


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
	human.build(Color(0.2, 0.45, 0.95), 2)
	human.equip(WeaponDefs.DEFS[0].id)
	pivot.rotation.y = deg_to_rad(-25)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(0.0, 1.35, 4.4)
	add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0))
	cam.current = true


# ------------------------------------------------------------------ UI
func _theme() -> Theme:
	var th := Theme.new()
	var mk := func(bg: Color, border: Color, bw: int = 1) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = border
		s.set_border_width_all(bw)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		return s
	th.set_stylebox("normal", "Button", mk.call(Color(0.06, 0.07, 0.08, 0.85), Color(1, 1, 1, 0.2)))
	th.set_stylebox("hover", "Button", mk.call(Color(0.14, 0.15, 0.17, 0.95), Color(1.0, 0.8, 0.25, 0.9)))
	th.set_stylebox("pressed", "Button", mk.call(Color(1.0, 0.8, 0.25, 0.95), Color(1.0, 0.8, 0.25)))
	th.set_stylebox("disabled", "Button", mk.call(Color(0.05, 0.05, 0.06, 0.6), Color(1, 1, 1, 0.08)))
	th.set_color("font_color", "Button", Color(0.92, 0.92, 0.9))
	th.set_color("font_hover_color", "Button", Color(1, 1, 1))
	th.set_color("font_pressed_color", "Button", Color(0.05, 0.05, 0.05))
	th.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.5))
	th.set_font_size("font_size", "Button", 18)
	th.set_font_size("font_size", "Label", 16)
	th.set_color("font_color", "Label", Color(0.9, 0.92, 0.9))
	return th


class MapCard extends Control:
	var info: Dictionary
	var map_name: String
	var selected := false
	var hover := false
	var cb: Callable

	func _init(n: String, i: Dictionary, c: Callable) -> void:
		map_name = n
		info = i
		cb = c
		custom_minimum_size = Vector2(230, 150)
		mouse_entered.connect(func(): hover = true; queue_redraw(); Sfx.play_ui("ui_hover", -10.0))
		mouse_exited.connect(func(): hover = false; queue_redraw())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			cb.call(map_name)
			Sfx.play_ui("ui_click")

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var base: Color = info.col
		draw_rect(r, Color(0.04, 0.05, 0.06, 0.9))
		var g := Rect2(Vector2(6, 6), Vector2(size.x - 12, size.y - 52))
		draw_rect(g, base.darkened(0.35))
		for i in 8:
			draw_rect(Rect2(g.position + Vector2(0, g.size.y * i / 8.0), Vector2(g.size.x, g.size.y / 8.0)), Color(base.r, base.g, base.b, 0.04 * i))
		for rc in info.rects:
			var rr := Rect2(g.position + rc.position * g.size, rc.size * g.size)
			draw_rect(rr, base.lightened(0.25))
			draw_rect(rr, base.lightened(0.55), false, 1.0)
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(12, size.y - 28), map_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 18, Color.WHITE)
		draw_string(f, Vector2(12, size.y - 10), info.tag, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 12, Color(1, 1, 1, 0.6))
		var bc := Color(1.0, 0.8, 0.25) if selected else (Color(1, 1, 1, 0.6) if hover else Color(1, 1, 1, 0.18))
		draw_rect(r, bc, false, 3.0 if selected else 1.5)
		if selected:
			draw_rect(Rect2(Vector2(size.x - 34, 8), Vector2(26, 16)), Color(1.0, 0.8, 0.25))
			draw_string(f, Vector2(size.x - 31, 21), "SET", HORIZONTAL_ALIGNMENT_LEFT, 24, 12, Color(0, 0, 0))


func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.theme = _theme()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(ui)
	# left panel
	var left := PanelContainer.new()
	left.position = Vector2(40, 40)
	left.custom_minimum_size = Vector2(400, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.04, 0.82)
	sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(22)
	left.add_theme_stylebox_override("panel", sb)
	ui.add_child(left)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	left.add_child(v)
	var title := Label.new()
	title.text = "ARVINER"
	title.add_theme_font_size_override("font_size", 56)
	v.add_child(title)
	var sub := Label.new()
	sub.text = "BODYCAM TACTICAL SIMULATION"
	sub.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
	sub.add_theme_font_size_override("font_size", 14)
	v.add_child(sub)
	v.add_child(HSeparator.new())
	v.add_child(_label("MODE"))
	var bg := ButtonGroup.new()
	for m in SessionState.MODES:
		var b := Button.new()
		b.text = m
		b.toggle_mode = true
		b.button_group = bg
		b.button_pressed = (m == SessionState.selected_mode)
		b.pressed.connect(func(): SessionState.selected_mode = m; mode_desc.text = MODE_INFO[m]; Sfx.play_ui("ui_click"))
		b.mouse_entered.connect(func(): Sfx.play_ui("ui_hover", -10.0))
		v.add_child(b)
		mode_btns.append(b)
	var mp := Button.new()
	mp.text = "MULTIPLAYER  //  SOON"
	mp.disabled = true
	v.add_child(mp)
	mode_desc = Label.new()
	mode_desc.text = MODE_INFO[SessionState.selected_mode]
	mode_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_desc.custom_minimum_size = Vector2(350, 0)
	mode_desc.modulate = Color(1, 1, 1, 0.65)
	v.add_child(mode_desc)
	v.add_child(HSeparator.new())
	v.add_child(_label("BOTS PER TEAM"))
	var hb := HBoxContainer.new()
	var minus := Button.new()
	minus.text = "-"
	var plus := Button.new()
	plus.text = "+"
	bots_label = Label.new()
	bots_label.custom_minimum_size = Vector2(60, 0)
	bots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minus.pressed.connect(func(): SessionState.bots_per_team = maxi(1, SessionState.bots_per_team - 1); _refresh())
	plus.pressed.connect(func(): SessionState.bots_per_team = mini(8, SessionState.bots_per_team + 1); _refresh())
	hb.add_child(minus)
	hb.add_child(bots_label)
	hb.add_child(plus)
	v.add_child(hb)
	v.add_child(_label("DIFFICULTY"))
	var hd := HBoxContainer.new()
	var dm := Button.new()
	dm.text = "<"
	var dp := Button.new()
	dp.text = ">"
	diff_label = Label.new()
	diff_label.custom_minimum_size = Vector2(150, 0)
	diff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dm.pressed.connect(func(): SessionState.difficulty = (SessionState.difficulty + 3) % 4; _refresh())
	dp.pressed.connect(func(): SessionState.difficulty = (SessionState.difficulty + 1) % 4; _refresh())
	hd.add_child(dm)
	hd.add_child(diff_label)
	hd.add_child(dp)
	v.add_child(hd)
	v.add_child(HSeparator.new())
	v.add_child(_slider("MOUSE SENSITIVITY", 0.0006, 0.006, SessionState.mouse_sensitivity, func(x): SessionState.mouse_sensitivity = x))
	v.add_child(_slider("FIELD OF VIEW", 70.0, 110.0, SessionState.fov, func(x): SessionState.fov = x))
	v.add_child(_slider("VOLUME", 0.0, 1.0, SessionState.master_volume, func(x): SessionState.master_volume = x))
	var ts := CheckBox.new()
	ts.text = "SHOW DATE / TIMESTAMP"
	ts.button_pressed = SessionState.show_timestamp
	ts.toggled.connect(func(on): SessionState.show_timestamp = on)
	v.add_child(ts)
	# bottom map row
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	ui.add_child(row)
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.offset_left = 480.0
	row.offset_right = -40.0
	row.offset_top = -230.0
	row.offset_bottom = -40.0
	for m in SessionState.MAPS:
		var card := MapCard.new(m, MAP_INFO[m], _select_map)
		card.selected = (m == SessionState.selected_map)
		row.add_child(card)
		map_cards.append(card)
	map_desc = Label.new()
	map_desc.position = Vector2(480, 0)
	map_desc.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	map_desc.offset_left = 480.0
	map_desc.offset_top = -270.0
	map_desc.offset_bottom = -235.0
	map_desc.text = MAP_INFO[SessionState.selected_map].desc
	map_desc.modulate = Color(1, 1, 1, 0.8)
	ui.add_child(map_desc)
	# weapon picker (right-center)
	var wp := VBoxContainer.new()
	wp.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	wp.offset_left = -330.0
	wp.offset_right = -40.0
	wp.offset_top = -120.0
	ui.add_child(wp)
	wp.add_child(_label("LOADOUT PREVIEW"))
	var wh := HBoxContainer.new()
	var wl := Button.new()
	wl.text = "<"
	var wr := Button.new()
	wr.text = ">"
	wpn_label = Label.new()
	wpn_label.custom_minimum_size = Vector2(190, 0)
	wpn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wpn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wl.pressed.connect(func(): _cycle_weapon(-1))
	wr.pressed.connect(func(): _cycle_weapon(1))
	wh.add_child(wl)
	wh.add_child(wpn_label)
	wh.add_child(wr)
	wp.add_child(wh)
	var hint := Label.new()
	hint.text = "Drag to rotate the operator"
	hint.modulate = Color(1, 1, 1, 0.45)
	wp.add_child(hint)
	# start
	var start := Button.new()
	start.text = "DEPLOY"
	start.add_theme_font_size_override("font_size", 28)
	start.custom_minimum_size = Vector2(300, 66)
	start.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	start.offset_left = -340.0
	start.offset_right = -40.0
	start.offset_top = 40.0
	start.offset_bottom = 106.0
	start.pressed.connect(_start)
	start.mouse_entered.connect(func(): Sfx.play_ui("ui_hover", -10.0))
	ui.add_child(start)
	var quit := Button.new()
	quit.text = "QUIT"
	quit.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quit.offset_left = -340.0
	quit.offset_right = -40.0
	quit.offset_top = 116.0
	quit.offset_bottom = 156.0
	quit.pressed.connect(func(): get_tree().quit())
	ui.add_child(quit)
	_refresh()


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
	return l


func _slider(text: String, mn: float, mx: float, val: float, cb: Callable) -> Control:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(180, 0)
	l.add_theme_font_size_override("font_size", 13)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = (mx - mn) / 200.0
	s.value = val
	s.custom_minimum_size = Vector2(170, 20)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(cb)
	h.add_child(s)
	return h


func _refresh() -> void:
	bots_label.text = str(SessionState.bots_per_team)
	diff_label.text = SessionState.DIFFICULTIES[SessionState.difficulty]
	wpn_label.text = WeaponDefs.DEFS[wpn_idx].name


func _select_map(n: String) -> void:
	SessionState.selected_map = n
	for c in map_cards:
		c.selected = (c.map_name == n)
		c.queue_redraw()
	map_desc.text = MAP_INFO[n].desc


func _cycle_weapon(d: int) -> void:
	wpn_idx = (wpn_idx + d + WeaponDefs.DEFS.size()) % WeaponDefs.DEFS.size()
	human.equip(WeaponDefs.DEFS[wpn_idx].id)
	Sfx.play_ui("draw", -8.0)
	_refresh()


func _start() -> void:
	Sfx.play_ui("ui_click")
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		drag = e.pressed
	elif e is InputEventMouseMotion and drag:
		yaw_vel += e.relative.x * 0.01


func _process(delta: float) -> void:
	t += delta
	yaw_vel = lerpf(yaw_vel, 0.0, delta * 3.0)
	pivot.rotation.y += (yaw_vel * 2.0 + 0.12 * (0.0 if drag else 1.0)) * delta + (yaw_vel * 0.0)
	cam.position.x = sin(t * 0.25) * 0.25
	cam.position.y = 1.35 + sin(t * 0.18) * 0.05
	cam.look_at(Vector3(0, 1.0, 0))
