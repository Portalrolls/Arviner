class_name PauseMenu
extends Control
## Esc menu and match-end screen. Rig-only extras: admin panel and "open to network".

signal resume
signal restart
signal admin
signal leave

var game: Node
var panel: PanelContainer
var col: VBoxContainer
var view := "main"
var _status: Label
var f_port: LineEdit
var f_pass: LineEdit
var _end_text := ""


func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UIKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	panel = UIKit.panel(520)
	c.add_child(panel)
	col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	visible = false


func open_menu() -> void:
	_end_text = ""
	view = "main"
	visible = true
	_build()


func show_end(text: String) -> void:
	_end_text = text
	view = "end"
	visible = true
	_build()


func close_menu() -> void:
	visible = false


func _clear() -> void:
	for ch in col.get_children():
		col.remove_child(ch)
		ch.queue_free()


func _go(v: String) -> void:
	view = v
	_build()


func _rig_admin() -> bool:
	return game.mode == "TRAINING RIG" and (not Net.active or Net.is_host)


func _build() -> void:
	_clear()
	match view:
		"end": _build_end()
		"settings": _build_settings()
		"net": _build_net()
		_: _build_main()


func _build_main() -> void:
	col.add_child(UIKit.label("Меню", UIKit.S_TITLE))
	col.add_child(UIKit.button("Продолжить", func(): resume.emit(), true))
	if _rig_admin():
		col.add_child(UIKit.button("Админ-панель", func(): admin.emit()))
		if not Net.active:
			col.add_child(UIKit.button("Открыть для сети", func(): _go("net")))
		else:
			col.add_child(UIKit.rule())
			col.add_child(UIKit.label("Сервер открыт на порту %d" % _port_now()))
			col.add_child(UIKit.caption("Игроков: %d. Адрес для друзей: %s" % [Net.peers.size(), _addr_hint()]))
			col.add_child(UIKit.button("Закрыть сервер", func(): _close_server()))
			col.add_child(UIKit.rule())
	elif Net.active:
		col.add_child(UIKit.caption("Вы в онлайн-игре. Игра продолжается, пока открыто меню."))
	col.add_child(UIKit.button("Настройки", func(): _go("settings")))
	col.add_child(UIKit.button("Выйти", func(): leave.emit()))


func _build_end() -> void:
	col.add_child(UIKit.label(_end_text, UIKit.S_TITLE))
	if not Net.active:
		col.add_child(UIKit.button("Играть снова", func(): restart.emit(), true))
	col.add_child(UIKit.button("Выйти в меню", func(): leave.emit(), Net.active))


func _build_settings() -> void:
	col.add_child(UIKit.label("Настройки", UIKit.S_TITLE))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 520)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(SettingsPanel.new())
	col.add_child(sc)
	col.add_child(UIKit.button("Назад", func(): _go("main")))


func _build_net() -> void:
	col.add_child(UIKit.label("Открыть для сети", UIKit.S_TITLE))
	col.add_child(UIKit.caption("Другие игроки смогут зайти на этот полигон по вашему адресу и порту. Хост сам является сервером. Нужно открыть UDP-порт на роутере. Трафик шифруется."))
	f_port = LineEdit.new()
	f_port.text = "27015"
	f_pass = LineEdit.new()
	f_pass.secret = true
	f_pass.placeholder_text = "Без пароля"
	col.add_child(UIKit.field("Порт", f_port))
	col.add_child(UIKit.field("Пароль комнаты", f_pass))
	col.add_child(UIKit.button("Открыть", _open_server, true))
	_status = UIKit.label("", UIKit.S_BODY, UIKit.ACCENT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status)
	col.add_child(UIKit.button("Назад", func(): _go("main")))


func _open_server() -> void:
	var port := clampi(int(f_port.text), 1024, 65535)
	var err := Net.host_live(game, port, SessionState.player_name, f_pass.text)
	if err != OK:
		_status.text = "Не удалось открыть сервер (код %d). Возможно, порт занят." % err
		return
	game.get_tree().paused = false
	_go("main")


func _close_server() -> void:
	Net.close()
	_go("main")


func _port_now() -> int:
	return Net.port


func _addr_hint() -> String:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return ", ".join(out) if not out.is_empty() else "внешний адрес узнайте у провайдера"
