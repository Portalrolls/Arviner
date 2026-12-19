extends Node

func _ready() -> void:
	_bind("move_forward", KEY_W)
	_bind("move_back", KEY_S)
	_bind("move_left", KEY_A)
	_bind("move_right", KEY_D)
	_bind("sprint", KEY_SHIFT)
	_bind("reload", KEY_R)
	_bind("inspect", KEY_V)
	_bind("slot_1", KEY_1)
	_bind("slot_2", KEY_2)
	_bind("slot_3", KEY_3)
	_bind("throw_grenade", KEY_G)
	_bind("bandage", KEY_B)
	_bind("melee", KEY_F)
	_bind("xray_toggle", KEY_X)
	_bind("slot_4", KEY_4)
	_bind("slot_5", KEY_5)
	_bind_mouse("fire", MOUSE_BUTTON_LEFT)

func _bind(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)

func _bind_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)
