class_name Hud
extends CanvasLayer
## Bodycam HUD: all drawn procedurally. Pause + match-end menus are real buttons.

signal resume_pressed
signal restart_pressed
signal lobby_pressed

var game: Node
var player: Player
var canvas: Control
var font: Font
var mono: Font
var t := 0.0
var feed: Array = []                 # [text, color, age]
var msgs: Array = []                 # [text, age]
var hit_t := 0.0
var hit_kill := false
var hurt_marks: Array = []           # [angle, age]
var xray_zone := ""
var xray_t := 0.0
var xray_total := 2.2
var rec_start := 0.0
var show_scores := false
var pause_box: Control
var end_box: Control
var end_label: Label
var dev_visible := false
var fps_on := false
var death_text := ""
var banner_text := ""
var banner_t := 0.0

const ZC := {"HEAD": Vector2(0, -78), "TORSO": Vector2(0, -30), "L_ARM": Vector2(-30, -32), "R_ARM": Vector2(30, -32), "L_LEG": Vector2(-11, 36), "R_LEG": Vector2(11, 36)}


func setup(g: Node, p: Player) -> void:
	game = g
	player = p
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = ThemeDB.fallback_font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Menlo", "Liberation Mono", "monospace"])
	mono = sf
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_hud)
	add_child(canvas)
	_build_menus()
	p.hurt.connect(_on_hurt)
	p.xray.connect(_on_xray)
	p.message.connect(func(m): msgs.append([m, 0.0]))
	p.ws.hit_marker.connect(func(zone, kill): hit_t = 0.28; hit_kill = kill or zone == "HEAD")
	rec_start = Time.get_ticks_msec() * 0.001


func _on_hurt(zone: String, from_dir: Vector3) -> void:
	var local := player.global_transform.basis.inverse() * from_dir
	hurt_marks.append([atan2(local.x, -local.z), 0.0])


func _on_xray(zone: String, secs: float) -> void:
	xray_zone = zone
	xray_t = secs
	xray_total = secs


func add_feed(text: String, color: Color = Color.WHITE) -> void:
	feed.append([text, color, 0.0])
	if feed.size() > 6:
		feed.pop_front()


func banner(text: String, secs: float = 2.5) -> void:
	banner_text = text
	banner_t = secs


func _process(delta: float) -> void:
	t += delta
	for f in feed:
		f[2] += delta
	feed = feed.filter(func(f): return f[2] < 7.0)
	for m in msgs:
		m[1] += delta
	msgs = msgs.filter(func(m): return m[1] < 2.6)
	for h in hurt_marks:
		h[1] += delta
	hurt_marks = hurt_marks.filter(func(h): return h[1] < 1.4)
	hit_t = maxf(0.0, hit_t - delta)
	xray_t = maxf(0.0, xray_t - delta)
	banner_t = maxf(0.0, banner_t - delta)
	show_scores = Input.is_action_pressed("scoreboard")
	canvas.queue_redraw()


# ------------------------------------------------------------------ menus
func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 48)
	b.pressed.connect(cb)
	b.pressed.connect(func(): Sfx.play_ui("ui_click"))
	b.mouse_entered.connect(func(): Sfx.play_ui("ui_hover", -8.0))
	return b


func _build_menus() -> void:
	pause_box = _panel_box("PAUSED", [["RESUME", func(): resume_pressed.emit()], ["RESTART", func(): restart_pressed.emit()], ["BACK TO LOBBY", func(): lobby_pressed.emit()]])
	pause_box.visible = false
	add_child(pause_box)
	end_box = _panel_box("", [["PLAY AGAIN", func(): restart_pressed.emit()], ["BACK TO LOBBY", func(): lobby_pressed.emit()]])
	end_label = end_box.get_meta("title")
	end_box.visible = false
	add_child(end_box)


func _panel_box(title: String, items: Array) -> Control:
	var root := ColorRect.new()
	root.color = Color(0, 0, 0, 0.55)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	c.add_child(v)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	root.set_meta("title", l)
	for it in items:
		v.add_child(_btn(it[0], it[1]))
	return root


func show_pause(v: bool) -> void:
	pause_box.visible = v


func show_end(text: String) -> void:
	end_label.text = text
	end_box.visible = true


# ------------------------------------------------------------------ drawing
func _txt(pos: Vector2, s: String, size: int = 20, col: Color = Color.WHITE, f: Font = null, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var ff: Font = f if f else mono
	canvas.draw_string_outline(ff, pos, s, align, width, size, 3, Color(0, 0, 0, 0.7 * col.a))
	canvas.draw_string(ff, pos, s, align, width, size, col)


func _draw_hud() -> void:
	if player == null or not is_instance_valid(player):
		return
	var sz := canvas.size
	var c := canvas
	var white := Color(0.95, 0.96, 0.95)
	# REC + timestamp
	var blink := fmod(t, 1.2) < 0.7
	if blink:
		c.draw_circle(Vector2(46, 46), 8, Color(0.95, 0.1, 0.08))
	_txt(Vector2(64, 53), "REC", 22, white)
	var el := int(Time.get_ticks_msec() * 0.001 - rec_start)
	_txt(Vector2(120, 53), "%02d:%02d:%02d" % [el / 3600, (el / 60) % 60, el % 60], 22, white)
	if SessionState.show_timestamp:
		var dt := Time.get_datetime_dict_from_system()
		_txt(Vector2(36, 82), "%04d-%02d-%02d  %02d:%02d:%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second], 17, Color(0.85, 0.88, 0.85, 0.9))
	_txt(Vector2(36, 104), "ARVINER BC-01  //  %s" % SessionState.selected_map, 15, Color(0.75, 0.8, 0.75, 0.8))
	if fps_on:
		_txt(Vector2(36, 126), "%d FPS" % Engine.get_frames_per_second(), 15, Color(0.7, 1.0, 0.7))
	# compass
	_draw_compass(sz)
	# mode / score
	_draw_score(sz)
	_draw_bomb(sz)
	# kill feed
	var fy := 90.0
	for f in feed:
		var a := clampf(2.0 - f[2] * 0.3, 0.0, 1.0) if f[2] > 4.5 else 1.0
		var col: Color = f[1]
		col.a = a
		_txt(Vector2(sz.x - 36, fy), f[0], 18, col, null, HORIZONTAL_ALIGNMENT_RIGHT, 700)
		fy += 26.0
	# crosshair
	if player.alive and not player.wheel_open:
		_draw_crosshair(sz)
	# hit marker
	if hit_t > 0.0:
		var ctr := sz * 0.5
		var col := Color(1, 0.15, 0.1) if hit_kill else Color(1, 1, 1)
		col.a = clampf(hit_t / 0.28, 0.0, 1.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			c.draw_line(ctr + d * 7.0, ctr + d * 15.0, col, 2.5, true)
	# damage direction
	for h in hurt_marks:
		var a: float = clampf(1.0 - h[1] / 1.4, 0.0, 1.0)
		var ctr := sz * 0.5
		var ang: float = h[0]
		var p0 := ctr + Vector2(sin(ang), -cos(ang)) * 170.0
		var p1 := ctr + Vector2(sin(ang), -cos(ang)) * 215.0
		var side := Vector2(cos(ang), sin(ang)) * 22.0
		c.draw_colored_polygon(PackedVector2Array([p1, p0 + side, p0 - side]), Color(0.9, 0.05, 0.03, a * 0.85))
	_draw_status(sz)
	_draw_weapons(sz)
	if xray_t > 0.0:
		_draw_xray(sz)
	if player.wheel_open:
		_draw_wheel(sz)
	# messages
	var my := sz.y - 230.0
	for m in msgs:
		var a := clampf(2.6 - m[1], 0.0, 1.0)
		_txt(Vector2(0, my), m[0], 22, Color(1.0, 0.85, 0.3, a), null, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		my -= 28.0
	if banner_t > 0.0:
		_txt(Vector2(0, sz.y * 0.28), banner_text, 44, Color(1, 1, 1, clampf(banner_t, 0.0, 1.0)), null, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	if not player.alive:
		_txt(Vector2(0, sz.y * 0.45), "SIGNAL LOST", 56, Color(0.95, 0.15, 0.1), null, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		_txt(Vector2(0, sz.y * 0.45 + 44), death_text, 22, Color(0.9, 0.9, 0.9), null, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	if show_scores:
		_draw_scores(sz)


func _draw_compass(sz: Vector2) -> void:
	var yaw := rad_to_deg(-player.yaw)
	yaw = fposmod(yaw, 360.0)
	var cx := sz.x * 0.5
	var base := floorf(yaw / 5.0) * 5.0
	for i in range(-14, 15):
		var deg := base + i * 5.0
		var x := cx + (deg - yaw) * 8.0
		var norm := fposmod(deg, 360.0)
		var a := clampf(1.0 - absf(x - cx) / 130.0, 0.0, 1.0) * 0.8
		var len := 10.0 if int(norm) % 15 == 0 else 5.0
		canvas.draw_line(Vector2(x, 36), Vector2(x, 36 + len), Color(1, 1, 1, a), 1.5)
		if int(norm) % 45 == 0:
			var lab: String = {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}[int(norm)]
			_txt(Vector2(x - 20, 66), lab, 16, Color(1, 1, 1, a + 0.15), null, HORIZONTAL_ALIGNMENT_CENTER, 40)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(cx, 34), Vector2(cx - 5, 26), Vector2(cx + 5, 26)]), Color(1, 0.8, 0.2))


func _draw_score(sz: Vector2) -> void:
	var txt := SessionState.selected_mode
	if game and game.has_method("score_text"):
		txt = game.score_text()
	_txt(Vector2(0, 100), txt, 18, Color(0.9, 0.9, 0.9, 0.9), null, HORIZONTAL_ALIGNMENT_CENTER, sz.x)


func _draw_bomb(sz: Vector2) -> void:
	if game == null or not ("bomb" in game) or game.bomb == null:
		return
	var b: BombMode = game.bomb
	var c := canvas
	var amber := Color(1.0, 0.75, 0.2)
	var tl := maxf(b.timer, 0.0)
	var head := ""
	match b.state:
		"FREEZE": head = "ROUND STARTS IN %d" % ceili(tl)
		"LIVE": head = "%d:%02d" % [int(tl) / 60, int(tl) % 60]
		"PLANTED": head = "C4  %02d.%d" % [int(tl), int(fmod(tl, 1.0) * 10.0)]
		"END": head = "ROUND OVER"
	var col := Color(1.0, 0.25, 0.2) if b.state == "PLANTED" and fmod(t, 0.6) < 0.35 else Color(0.95, 0.95, 0.95)
	_txt(Vector2(0, 148), head, 34, col, null, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	if b.prompt != "":
		_txt(Vector2(0, sz.y * 0.62), b.prompt, 22, amber, null, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	if b.progress > 0.0:
		var w := 320.0
		var r := Rect2(sz.x * 0.5 - w * 0.5, sz.y * 0.62 + 18, w, 10)
		c.draw_rect(r, Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(r.position, Vector2(w * clampf(b.progress, 0, 1), 10)), amber)
		c.draw_rect(r, Color(1, 1, 1, 0.5), false, 1.0)
	# off-screen site markers distance readout
	if game.player and is_instance_valid(game.player):
		for i in b.sites.size():
			var d: float = game.player.global_position.distance_to(b.sites[i])
			_txt(Vector2(sz.x - 190, 50 + i * 24), "SITE %s   %dm" % [["A", "B"][i], int(d)], 18, amber)
		if b.bomb and is_instance_valid(b.bomb):
			_txt(Vector2(sz.x - 190, 100), "C4 SITE %s" % ["A", "B"][b.bomb_site], 18, Color(1.0, 0.35, 0.3))


func _draw_crosshair(sz: Vector2) -> void:
	var ctr := sz * 0.5
	var ads := player.ads_t
	if ads > 0.85 or player.ws.def.get("type", "") == "melee" and false:
		return
	var a := 1.0 - ads
	var gap := 5.0 + clampf(player.speed_h, 0.0, 7.0) * 1.6 + player.ws.bloom * 14.0
	if player.ws.def.get("type", "") == "melee":
		canvas.draw_circle(ctr, 2.0, Color(1, 1, 1, 0.8 * a))
		return
	var col := Color(1, 1, 1, 0.85 * a)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
		canvas.draw_line(ctr + d * gap, ctr + d * (gap + 8.0), col, 2.0)
	canvas.draw_circle(ctr, 1.5, col)


func _zone_color(zone: String) -> Color:
	var d: float = player.wound_dmg.get(zone, 0.0)
	var k := clampf(d / 60.0, 0.0, 1.0)
	var base := Color(0.35, 0.9, 0.45).lerp(Color(0.95, 0.15, 0.1), k)
	if player.bleed.has(zone):
		base = base.lerp(Color(1, 0.0, 0.0), 0.5 + 0.5 * sin(t * 8.0))
	return base


func _draw_status(sz: Vector2) -> void:
	var o := Vector2(130, sz.y - 150)
	var c := canvas
	# body diagram
	var s := 1.0
	c.draw_circle(o + ZC["HEAD"] * s, 12, _zone_color("HEAD"))
	c.draw_rect(Rect2(o + Vector2(-17, -55), Vector2(34, 54)), _zone_color("TORSO"))
	c.draw_rect(Rect2(o + Vector2(-37, -55), Vector2(16, 52)), _zone_color("L_ARM"))
	c.draw_rect(Rect2(o + Vector2(21, -55), Vector2(16, 52)), _zone_color("R_ARM"))
	c.draw_rect(Rect2(o + Vector2(-17, 3), Vector2(15, 66)), _zone_color("L_LEG"))
	c.draw_rect(Rect2(o + Vector2(2, 3), Vector2(15, 66)), _zone_color("R_LEG"))
	# health
	var hp := int(ceil(player.hp))
	var hcol := Color(1, 1, 1).lerp(Color(1, 0.2, 0.15), clampf(1.0 - player.hp / 50.0, 0, 1))
	_txt(Vector2(190, sz.y - 105), "%03d" % hp, 54, hcol)
	_txt(Vector2(300, sz.y - 105), "/100", 20, Color(1, 1, 1, 0.6))
	c.draw_rect(Rect2(Vector2(190, sz.y - 90), Vector2(180, 6)), Color(1, 1, 1, 0.2))
	c.draw_rect(Rect2(Vector2(190, sz.y - 90), Vector2(180 * clampf(player.hp / player.max_hp, 0, 1), 6)), hcol)
	# bleeding lines
	var y := sz.y - 62.0
	for z in player.bleed:
		_txt(Vector2(190, y), "BLEEDING / %s%s" % [z.replace("_", " "), " x%d" % player.bleed[z] if player.bleed[z] > 1 else ""], 17, Color(1, 0.25, 0.2, 0.7 + 0.3 * sin(t * 8.0)))
		y += 21.0
	# bandages
	var bx := 190.0
	var by := sz.y - 150.0
	var i := 0
	for k in ["HEAD", "TORSO", "ARM", "LEG"]:
		var n: int = player.bandages[k]
		_txt(Vector2(bx + i * 62, by), "%s" % k.substr(0, 3), 13, Color(1, 1, 1, 0.65))
		for j in 3:
			c.draw_rect(Rect2(Vector2(bx + i * 62 + j * 14, by + 6), Vector2(10, 5)), Color(0.9, 0.9, 0.8) if j < n else Color(1, 1, 1, 0.18))
		i += 1


func _draw_weapons(sz: Vector2) -> void:
	var ws := player.ws
	var d := ws.def
	var right := sz.x - 40.0
	var by := sz.y - 64.0
	if d.type == "gun":
		_txt(Vector2(right - 360, by), "%03d" % ws.mags[ws.slot], 60, Color(1, 1, 1) if ws.mags[ws.slot] > d.mag * 0.25 else Color(1, 0.3, 0.2), null, HORIZONTAL_ALIGNMENT_RIGHT, 360)
		var res := "INF" if ws.infinite_ammo else "%03d" % ws.reserves[ws.slot]
		_txt(Vector2(right - 120, by), "/ " + res, 24, Color(1, 1, 1, 0.65), null, HORIZONTAL_ALIGNMENT_RIGHT, 120)
		_txt(Vector2(right - 360, by - 56), "%s  [%s]" % [d.name, ws.current_mode()], 16, Color(1, 1, 1, 0.75), null, HORIZONTAL_ALIGNMENT_RIGHT, 360)
		var bars: int = d.mag if d.mag <= 15 else 15
		var fill: int = int(ceil(float(ws.mags[ws.slot]) / d.mag * bars))
		for i in bars:
			canvas.draw_rect(Rect2(Vector2(right - 360 + 360.0 / bars * i + 2, by + 12), Vector2(360.0 / bars - 4, 4)), Color(1, 1, 1, 0.85) if i < fill else Color(1, 1, 1, 0.15))
	else:
		_txt(Vector2(right - 360, by), d.short, 40, Color(1, 1, 1), null, HORIZONTAL_ALIGNMENT_RIGHT, 360)
		_txt(Vector2(right - 360, by - 56), d.name, 16, Color(1, 1, 1, 0.75), null, HORIZONTAL_ALIGNMENT_RIGHT, 360)
	# grenades
	for g in 3:
		var gp := Vector2(right - 360 + 14 + g * 22, by + 36)
		canvas.draw_circle(gp, 7, Color(0.8, 0.9, 0.7, 0.9) if g < ws.grenades else Color(1, 1, 1, 0.15))
	_txt(Vector2(right - 270, by + 41), "G", 13, Color(1, 1, 1, 0.5))
	# slots
	for i in WeaponDefs.DEFS.size():
		var sd: Dictionary = WeaponDefs.DEFS[i]
		var x := right - 5 * 112.0 + i * 112.0
		var yy := by - 118.0
		var cur := i == ws.slot
		canvas.draw_rect(Rect2(Vector2(x, yy), Vector2(106, 38)), Color(1, 1, 1, 0.18) if cur else Color(0, 0, 0, 0.28))
		if cur:
			canvas.draw_rect(Rect2(Vector2(x, yy), Vector2(106, 38)), Color(1, 0.85, 0.3, 0.9), false, 2.0)
		_txt(Vector2(x + 8, yy + 25), "%02d" % (i + 1), 15, Color(1, 0.85, 0.3) if cur else Color(1, 1, 1, 0.5))
		_txt(Vector2(x + 36, yy + 25), sd.short, 14, Color(1, 1, 1, 1.0 if cur else 0.6))


func _bone_line(o: Vector2, a: Vector2, b: Vector2, col: Color, w: float = 3.0) -> void:
	canvas.draw_line(o + a, o + b, col, w, true)


func _draw_xray(sz: Vector2) -> void:
	var f := minf(clampf(xray_t / 0.5, 0.0, 1.0), clampf((xray_total - xray_t) / 0.2, 0.0, 1.0))
	var o := Vector2(sz.x - 190, sz.y * 0.5 - 20)
	canvas.draw_rect(Rect2(o + Vector2(-110, -190), Vector2(220, 400)), Color(0.02, 0.1, 0.14, 0.55 * f))
	canvas.draw_rect(Rect2(o + Vector2(-110, -190), Vector2(220, 400)), Color(0.2, 0.9, 1.0, 0.6 * f), false, 1.5)
	var bone := Color(0.85, 0.95, 1.0, 0.9 * f)
	var hurt := Color(1.0, 0.15, 0.1, f)
	var cb := func(z: String) -> Color: return hurt if z == xray_zone else bone
	canvas.draw_arc(o + Vector2(0, -135), 17, 0, TAU, 20, cb.call("HEAD"), 3.0)
	_bone_line(o, Vector2(-5, -112), Vector2(-5, -105), cb.call("HEAD"))
	_bone_line(o, Vector2(0, -105), Vector2(0, -10), cb.call("TORSO"), 4.0)
	for i in 6:
		var y := -98.0 + i * 11.0
		var wd := 22.0 + sin(float(i) / 5.0 * PI) * 10.0
		_bone_line(o, Vector2(0, y), Vector2(-wd, y + 8), cb.call("TORSO"), 2.0)
		_bone_line(o, Vector2(0, y), Vector2(wd, y + 8), cb.call("TORSO"), 2.0)
	_bone_line(o, Vector2(-32, -102), Vector2(32, -102), cb.call("TORSO"))
	_bone_line(o, Vector2(-18, -10), Vector2(18, -10), cb.call("TORSO"), 5.0)
	_bone_line(o, Vector2(-32, -102), Vector2(-42, -45), cb.call("L_ARM"))
	_bone_line(o, Vector2(-42, -45), Vector2(-46, 5), cb.call("L_ARM"))
	_bone_line(o, Vector2(32, -102), Vector2(42, -45), cb.call("R_ARM"))
	_bone_line(o, Vector2(42, -45), Vector2(46, 5), cb.call("R_ARM"))
	_bone_line(o, Vector2(-12, -8), Vector2(-14, 70), cb.call("L_LEG"), 4.0)
	_bone_line(o, Vector2(-14, 70), Vector2(-14, 145), cb.call("L_LEG"), 3.5)
	_bone_line(o, Vector2(12, -8), Vector2(14, 70), cb.call("R_LEG"), 4.0)
	_bone_line(o, Vector2(14, 70), Vector2(14, 145), cb.call("R_LEG"), 3.5)
	_txt(o + Vector2(-100, -168), "X-RAY / BONE SCAN", 15, Color(0.4, 0.95, 1.0, f), null)
	_txt(o + Vector2(-100, 196), "IMPACT: %s" % xray_zone.replace("_", " "), 16, hurt)
	# scanline
	var sy := o.y - 190.0 + fposmod(t * 160.0, 400.0)
	canvas.draw_line(Vector2(o.x - 110, sy), Vector2(o.x + 110, sy), Color(0.4, 0.95, 1.0, 0.25 * f), 2.0)


func _draw_wheel(sz: Vector2) -> void:
	var ctr := sz * 0.5
	canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.35))
	var names := {"HEAD": "HEAD", "TORSO": "TORSO", "L_ARM": "L ARM", "R_ARM": "R ARM", "L_LEG": "L LEG", "R_LEG": "R LEG"}
	for i in 6:
		var z: String = Player.ZONES[i]
		var a0 := -PI * 0.5 + (i - 0.5) * TAU / 6.0 + 0.03
		var a1 := -PI * 0.5 + (i + 0.5) * TAU / 6.0 - 0.03
		var sel := player.wheel_sel == z
		var wound: bool = player.bleed.has(z) or player.wound_dmg.get(z, 0.0) > 0.0
		var col := Color(0.1, 0.12, 0.12, 0.8)
		if wound:
			col = Color(0.35, 0.06, 0.05, 0.85)
		if sel:
			col = col.lerp(Color(1, 0.85, 0.3, 0.95), 0.55)
		var pts := PackedVector2Array()
		for k in 13:
			pts.append(ctr + Vector2.from_angle(lerpf(a0, a1, k / 12.0)) * 250.0)
		for k in 13:
			pts.append(ctr + Vector2.from_angle(lerpf(a1, a0, k / 12.0)) * 110.0)
		canvas.draw_colored_polygon(pts, col)
		var mid := Vector2.from_angle(-PI * 0.5 + i * TAU / 6.0)
		_txt(ctr + mid * 180.0 + Vector2(-60, -2), names[z], 22, Color.WHITE, null, HORIZONTAL_ALIGNMENT_CENTER, 120)
		var cat := player.category(z)
		_txt(ctr + mid * 180.0 + Vector2(-60, 22), "BANDAGES %d" % player.bandages[cat], 14, Color(1, 1, 1, 0.7), null, HORIZONTAL_ALIGNMENT_CENTER, 120)
	canvas.draw_circle(ctr + player.wheel_vec.limit_length(100.0) * 0.5, 6, Color(1, 0.85, 0.3))
	_txt(ctr + Vector2(-100, 6), "MEDICAL", 22, Color(1, 1, 1, 0.8), null, HORIZONTAL_ALIGNMENT_CENTER, 200)


func _draw_scores(sz: Vector2) -> void:
	var rows: Array = game.scoreboard_rows() if game and game.has_method("scoreboard_rows") else []
	var w := 640.0
	var h := 80.0 + rows.size() * 28.0
	var o := Vector2((sz.x - w) * 0.5, (sz.y - h) * 0.5)
	canvas.draw_rect(Rect2(o, Vector2(w, h)), Color(0, 0, 0, 0.7))
	canvas.draw_rect(Rect2(o, Vector2(w, h)), Color(1, 1, 1, 0.3), false, 1.5)
	_txt(o + Vector2(20, 36), "SCOREBOARD", 24, Color.WHITE)
	_txt(o + Vector2(w - 300, 36), "TEAM        K     D", 18, Color(1, 1, 1, 0.7))
	var y := 70.0
	for r in rows:
		var col: Color = Color(0.4, 0.65, 1.0) if r.team == "BLUE" else Color(1.0, 0.4, 0.35)
		if r.get("you", false):
			canvas.draw_rect(Rect2(o + Vector2(10, y - 20), Vector2(w - 20, 26)), Color(1, 1, 1, 0.1))
		_txt(o + Vector2(20, y), r.name, 18, col)
		_txt(o + Vector2(w - 300, y), "%-8s %3d   %3d" % [r.team, r.k, r.d], 18, col)
		y += 28.0
