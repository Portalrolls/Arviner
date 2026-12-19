extends CanvasLayer

var health_label: Label
var ammo_label: Label
var status_label: Label

func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	health_label = _make_label("100  |  HEALTH", 28)
	health_label.position = Vector2(42, 42)
	root.add_child(health_label)

	ammo_label = _make_label("30 / 120", 30)
	ammo_label.position = Vector2(42, 930)
	root.add_child(ammo_label)

	status_label = _make_label("BODYCAM  •  REC", 16)
	status_label.position = Vector2(42, 86)
	status_label.modulate = Color(0.82, 0.86, 0.82, 0.72)
	root.add_child(status_label)

func _make_label(value: String, size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.9, 0.92, 0.88, 0.88))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label

func set_ammo(current: int, reserve: int) -> void:
	if is_instance_valid(ammo_label):
		ammo_label.text = "%02d / %03d" % [current, reserve]

func set_status(value: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = value
