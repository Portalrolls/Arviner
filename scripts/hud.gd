extends CanvasLayer

var health_label: Label
var ammo_label: Label
var status_label: Label
var weapon_label: Label
var grenade_label: Label
var bandage_label: Label
var bleed_label: Label
var health_bar: ProgressBar
var slot_panels: Array[PanelContainer] = []
var damage_flash: ColorRect
var hit_marker: Label
var center_dot: ColorRect

func _ready() -> void:
	layer = 30
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	health_label = _label("100 / 100", 19)
	health_label.position = Vector2(38, 38)
	root.add_child(health_label)
	health_bar = ProgressBar.new()
	health_bar.position = Vector2(38, 68)
	health_bar.size = Vector2(210, 7)
	health_bar.show_percentage = false
	health_bar.max_value = 100
	root.add_child(health_bar)
	var rec := _label("● REC   BODYCAM 01", 14)
	rec.position = Vector2(38, 91)
	rec.modulate = Color(0.85, 0.9, 0.84, 0.8)
	root.add_child(rec)
	bleed_label = _label("", 13)
	bleed_label.position = Vector2(38, 119)
	bleed_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.24))
	root.add_child(bleed_label)
	weapon_label = _label("CARBINE", 17)
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_label.anchor_left = 1
	weapon_label.anchor_right = 1
	weapon_label.offset_left = -310
	weapon_label.offset_right = -38
	weapon_label.offset_top = -142
	weapon_label.offset_bottom = -114
	root.add_child(weapon_label)
	ammo_label = _label("30 / 120", 34)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_label.anchor_left = 1
	ammo_label.anchor_right = 1
	ammo_label.offset_left = -310
	ammo_label.offset_right = -38
	ammo_label.offset_top = -106
	ammo_label.offset_bottom = -62
	root.add_child(ammo_label)
	grenade_label = _label("G × 3", 15)
	grenade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grenade_label.anchor_left = 1
	grenade_label.anchor_right = 1
	grenade_label.offset_left = -150
	grenade_label.offset_right = -38
	grenade_label.offset_top = -58
	grenade_label.offset_bottom = -32
	root.add_child(grenade_label)
	bandage_label = _label("BANDAGE × 3", 13)
	bandage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bandage_label.anchor_left = 1
	bandage_label.anchor_right = 1
	bandage_label.offset_left = -190
	bandage_label.offset_right = -38
	bandage_label.offset_top = -30
	bandage_label.offset_bottom = -6
	root.add_child(bandage_label)
	status_label = _label("READY", 13)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.anchor_left = 0.5
	status_label.anchor_right = 0.5
	status_label.offset_left = -150
	status_label.offset_right = 150
	status_label.offset_top = 34
	status_label.offset_bottom = 60
	root.add_child(status_label)
	center_dot = ColorRect.new()
	center_dot.color = Color(0.94, 0.96, 0.92, 0.92)
	center_dot.size = Vector2(3, 3)
	center_dot.position = Vector2(-1.5, -1.5)
	center_dot.anchor_left = 0.5
	center_dot.anchor_right = 0.5
	center_dot.anchor_top = 0.5
	center_dot.anchor_bottom = 0.5
	center_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center_dot)
	hit_marker = _label("×", 30)
	hit_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hit_marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hit_marker.anchor_left = 0.5
	hit_marker.anchor_right = 0.5
	hit_marker.anchor_top = 0.5
	hit_marker.anchor_bottom = 0.5
	hit_marker.offset_left = -20
	hit_marker.offset_right = 20
	hit_marker.offset_top = -21
	hit_marker.offset_bottom = 21
	hit_marker.modulate.a = 0.0
	root.add_child(hit_marker)
	_build_slots(root)
	damage_flash = ColorRect.new()
	damage_flash.color = Color(0.65, 0.02, 0.015, 0.0)
	damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(damage_flash)
	set_weapon("CARBINE")

func _build_slots(root: Control) -> void:
	var row := HBoxContainer.new()
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -330
	row.offset_right = 330
	row.offset_top = -82
	row.offset_bottom = -18
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	root.add_child(row)
	for slot_name in ["01  CARBINE", "02  PISTOL", "03  SHOTGUN", "04  KNIFE", "05  HANDS"]:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(126, 54)
		var label := _label(slot_name, 10)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		panel.add_child(label)
		row.add_child(panel)
		slot_panels.append(panel)

func _label(value: String, size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.91, 0.94, 0.91, 0.94))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label

func set_ammo(current: int, reserve: int) -> void:
	if is_instance_valid(ammo_label):
		ammo_label.text = "%02d / %03d" % [current, reserve]

func set_status(value: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = value

func show_hit_marker(headshot: bool, killed: bool) -> void:
	if not is_instance_valid(hit_marker):
		return
	hit_marker.text = "✕" if killed else "×"
	hit_marker.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34) if headshot else Color(0.92, 0.96, 0.9))
	hit_marker.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(hit_marker, "modulate:a", 0.0, 0.24)
	if killed:
		set_status("TARGET NEUTRALIZED")
	elif headshot:
		set_status("HEADSHOT")

func set_weapon(value: String) -> void:
	if is_instance_valid(weapon_label):
		weapon_label.text = value
	if is_instance_valid(ammo_label) and (value == "COMBAT KNIFE" or value == "BARE HANDS"):
		ammo_label.text = "MELEE"
	var selected := 0
	match value:
		"SERVICE PISTOL": selected = 1
		"BREACH SHOTGUN": selected = 2
		"COMBAT KNIFE": selected = 3
		"BARE HANDS": selected = 4
	for i in range(slot_panels.size()):
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.13, 0.16, 0.16, 0.92) if i == selected else Color(0.035, 0.045, 0.05, 0.82)
		style.border_color = Color(0.78, 0.29, 0.19, 0.95) if i == selected else Color(0.5, 0.58, 0.56, 0.32)
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		slot_panels[i].add_theme_stylebox_override("panel", style)

func set_health(value: float, maximum: float) -> void:
	if is_instance_valid(health_label):
		health_label.text = "%03d / %03d" % [roundi(value), roundi(maximum)]
	if is_instance_valid(health_bar):
		health_bar.value = value
		health_bar.max_value = maximum

func set_grenades(value: int) -> void:
	if is_instance_valid(grenade_label):
		grenade_label.text = "G × %d" % value

func set_bandages(value: int) -> void:
	if is_instance_valid(bandage_label):
		bandage_label.text = "BANDAGE × %d" % value

func set_bleeding(active: bool, zone: String) -> void:
	if is_instance_valid(bleed_label):
		bleed_label.text = "BLEEDING  /  " + zone if active else ""

func flash_damage() -> void:
	if not is_instance_valid(damage_flash):
		return
	damage_flash.color.a = 0.28
	var tween := create_tween()
	tween.tween_property(damage_flash, "color:a", 0.0, 0.38)
