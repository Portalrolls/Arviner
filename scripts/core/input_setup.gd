extends Node
## Registers every input action at startup so the project needs no input map in project.godot.

func _ready() -> void:
	_key("move_forward", KEY_W)
	_key("move_back", KEY_S)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("sprint", KEY_ALT)
	_key("sneak", KEY_SHIFT)
	_key("interact", KEY_C)
	_key("crouch", KEY_CTRL)
	_key("jump", KEY_SPACE)
	_key("lean_left", KEY_Q)
	_key("lean_right", KEY_E)
	_key("reload", KEY_R)
	_key("inspect", KEY_V)
	_key("slot_1", KEY_1)
	_key("slot_2", KEY_2)
	_key("slot_3", KEY_3)
	_key("slot_4", KEY_4)
	_key("slot_5", KEY_5)
	_key("throw_grenade", KEY_G)
	_key("medical", KEY_B)
	_key("melee", KEY_F)
	_key("fire_mode", KEY_X)
	_key("scoreboard", KEY_TAB)
	_key("dev_panel", KEY_F2)
	_key("xray_toggle", KEY_F3)
	_key("pause", KEY_ESCAPE)
	_mouse("fire", MOUSE_BUTTON_LEFT)
	_mouse("aim", MOUSE_BUTTON_RIGHT)
	_mouse("next_weapon", MOUSE_BUTTON_WHEEL_UP)
	_mouse("prev_weapon", MOUSE_BUTTON_WHEEL_DOWN)


func _key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var e := InputEventKey.new()
	e.physical_keycode = key
	InputMap.action_add_event(action, e)


func _mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var e := InputEventMouseButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)
