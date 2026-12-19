extends Control

const GAME_SCENE := "res://scenes/game.tscn"
var map_names := ["TRAINING RIG", "WAREHOUSE", "URBAN BLOCK"]
var map_descriptions := ["Open testing range • cover • target lanes", "Industrial interior • containers • hard shadows", "Dense streets • alleys • close-range sightlines"]
var map_index := 0
var mode_index := 0
var map_buttons: Array[Button] = []
var mode_buttons: Array[Button] = []

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.018, 0.025, 0.03)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var glow := ColorRect.new()
	glow.color = Color(0.08, 0.12, 0.13, 0.32)
	glow.position = Vector2(0, 0)
	glow.size = Vector2(620, 1080)
	bg.add_child(glow)
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	left.add_theme_constant_override("separation", 18)
	left.add_theme_constant_override("margin_left", 42)
	left.add_theme_constant_override("margin_top", 42)
	left.add_theme_constant_override("margin_right", 32)
	left.add_theme_constant_override("margin_bottom", 36)
	root.add_child(left)
	var brand := _label("ARVINER", 34, Color(0.91, 0.94, 0.93))
	left.add_child(brand)
	left.add_child(_label("BODYCAM SYSTEM  /  FIELD OPERATIONS", 11, Color(0.55, 0.66, 0.65)))
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = Color(0.35, 0.48, 0.47, 0.45)
	left.add_child(line)
	left.add_child(_label("DEPLOYMENT", 12, Color(0.76, 0.38, 0.28)))
	left.add_child(_label("Select an environment", 23, Color(0.91, 0.94, 0.93)))
	for i in range(map_names.size()):
		var button := Button.new()
		button.custom_minimum_size = Vector2(340, 74)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = "%02d   %s\n       %s" % [i + 1, map_names[i], map_descriptions[i]]
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_select_map.bind(i))
		left.add_child(button)
		map_buttons.append(button)
	left.add_child(_label("GAME MODE", 12, Color(0.76, 0.38, 0.28)))
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	left.add_child(modes)
	for i in range(2):
		var button := Button.new()
		button.text = "PRACTICE" if i == 0 else "1V1 BOT"
		button.custom_minimum_size = Vector2(160, 42)
		button.pressed.connect(_select_mode.bind(i))
		modes.add_child(button)
		mode_buttons.append(button)
	var start := Button.new()
	start.text = "DEPLOY  →"
	start.custom_minimum_size = Vector2(340, 58)
	start.add_theme_font_size_override("font_size", 18)
	start.pressed.connect(_start_game)
	left.add_spacer(false)
	left.add_child(start)
	left.add_child(_label("MULTIPLAYER  /  PLANNED", 10, Color(0.42, 0.5, 0.5)))
	var right := Control.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	var viewport_box := SubViewportContainer.new()
	viewport_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport_box.stretch = true
	right.add_child(viewport_box)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(900, 900)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.world_3d = World3D.new()
	viewport_box.add_child(viewport)
	var preview := Node3D.new()
	viewport.add_child(preview)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.66)
	env.ambient_light_energy = 0.8
	environment.environment = env
	preview.add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, -35, 0)
	key.light_energy = 1.5
	key.shadow_enabled = true
	preview.add_child(key)
	var mannequin := Node3D.new()
	preview.add_child(mannequin)
	_add_preview_part(mannequin, Vector3(0, 1.0, 0), Vector3(0.48, 0.78, 0.28), Color(0.12, 0.16, 0.17))
	_add_preview_part(mannequin, Vector3(0, 1.62, 0), Vector3(0.34, 0.34, 0.32), Color(0.3, 0.34, 0.34))
	_add_preview_part(mannequin, Vector3(-0.34, 1.02, 0), Vector3(0.16, 0.76, 0.17), Color(0.1, 0.13, 0.14))
	_add_preview_part(mannequin, Vector3(0.34, 1.02, 0), Vector3(0.16, 0.76, 0.17), Color(0.1, 0.13, 0.14))
	_add_preview_part(mannequin, Vector3(-0.14, 0.36, 0), Vector3(0.19, 0.75, 0.2), Color(0.08, 0.1, 0.11))
	_add_preview_part(mannequin, Vector3(0.14, 0.36, 0), Vector3(0.19, 0.75, 0.2), Color(0.08, 0.1, 0.11))
	var cam := Camera3D.new()
	cam.position = Vector3(3.2, 1.65, 4.7)
	cam.look_at(Vector3(0, 1.0, 0))
	cam.fov = 34
	preview.add_child(cam)
	cam.current = true
	var info := VBoxContainer.new()
	info.anchor_left = 1
	info.anchor_right = 1
	info.anchor_top = 1
	info.anchor_bottom = 1
	info.offset_left = -330
	info.offset_right = -34
	info.offset_top = -170
	info.offset_bottom = -34
	info.add_child(_label("OPERATOR  /  RIG-01", 15, Color(0.9, 0.93, 0.9)))
	info.add_child(_label("FIELD TEST CONFIGURATION", 10, Color(0.55, 0.65, 0.64)))
	right.add_child(info)
	_refresh_selection()

func _add_preview_part(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var primitive := CapsuleMesh.new()
	primitive.radius = minf(size.x, size.z) * 0.5
	primitive.height = size.y
	mesh.mesh = primitive
	mesh.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.72
	mesh.material_override = mat
	parent.add_child(mesh)

func _label(value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _select_map(index: int) -> void:
	map_index = index
	_refresh_selection()

func _select_mode(index: int) -> void:
	mode_index = index
	_refresh_selection()

func _refresh_selection() -> void:
	for i in range(map_buttons.size()):
		map_buttons[i].modulate = Color(1, 1, 1) if i == map_index else Color(0.65, 0.7, 0.7)
	for i in range(mode_buttons.size()):
		mode_buttons[i].modulate = Color(1, 1, 1) if i == mode_index else Color(0.65, 0.7, 0.7)

func _start_game() -> void:
	SessionState.selected_map = map_names[map_index]
	SessionState.selected_mode = "PRACTICE" if mode_index == 0 else "1V1 BOT"
	get_tree().change_scene_to_file(GAME_SCENE)
