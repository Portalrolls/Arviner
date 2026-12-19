class_name SettingsPanel
extends VBoxContainer
## Settings used by both the lobby and the in-game pause menu. Changes apply and save immediately.

const CONTROLS := [
	["Движение", "W A S D"], ["Бег", "Alt или двойное W"], ["Красться", "Shift (удерживать)"], ["Присесть", "Ctrl"],
	["Прыжок / залезть на уступ", "Пробел"], ["Наклон", "Q / E"], ["Огонь / прицел", "ЛКМ / ПКМ"],
	["Перезарядка / осмотр", "R / V"], ["Оружие", "1-5, колесо мыши"], ["Граната / удар", "G / F"],
	["Режим огня", "X"], ["Медицина", "B (удерживать)"], ["Закладка / разминирование", "C (удерживать)"],
	["Счёт", "Tab"], ["Админ-панель (полигон)", "F2"], ["Рентген", "F3"], ["Меню", "Esc"],
]


func _init() -> void:
	add_theme_constant_override("separation", 12)
	add_child(UIKit.heading("Игра"))
	add_child(UIKit.slider_row("Чувствительность мыши", 0.0006, 0.006, SessionState.mouse_sensitivity, func(x): SessionState.mouse_sensitivity = x; SessionState.save_profile(), "%.4f"))
	add_child(UIKit.slider_row("Угол обзора", 70.0, 110.0, SessionState.fov, func(x): SessionState.fov = x; SessionState.save_profile(), "%.0f"))
	add_child(UIKit.check("Показывать дату и время на записи", SessionState.show_timestamp, func(on): SessionState.show_timestamp = on; SessionState.save_profile()))
	add_child(UIKit.check("Показывать FPS", SessionState.show_fps, func(on): SessionState.show_fps = on; SessionState.save_profile()))
	add_child(UIKit.rule())
	add_child(UIKit.heading("Изображение"))
	add_child(UIKit.slider_row("Эффект нагрудной камеры", 0.0, 1.5, SessionState.fx_strength, func(x): SessionState.fx_strength = x; SessionState.save_profile(), "%.2f"))
	add_child(UIKit.caption("0 отключает искажение, шум и сжатие. Меняется со следующей карты."))
	add_child(UIKit.check("Полный экран", SessionState.fullscreen, func(on): SessionState.fullscreen = on; SessionState.apply_display(); SessionState.save_profile()))
	add_child(UIKit.check("Вертикальная синхронизация", SessionState.vsync, func(on): SessionState.vsync = on; SessionState.apply_display(); SessionState.save_profile()))
	add_child(UIKit.rule())
	add_child(UIKit.heading("Звук"))
	add_child(UIKit.slider_row("Общая громкость", 0.0, 1.0, SessionState.master_volume, func(x): SessionState.master_volume = x; SessionState.save_profile(), "%.2f"))
	add_child(UIKit.rule())
	add_child(UIKit.heading("Управление"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 4)
	for row in CONTROLS:
		grid.add_child(UIKit.label(row[0], UIKit.S_BODY, UIKit.MUTED))
		grid.add_child(UIKit.label(row[1]))
	add_child(grid)
