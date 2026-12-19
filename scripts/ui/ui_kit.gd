class_name UIKit
extends RefCounted
## Shared look for every menu: flat solid surfaces, one accent colour, square corners,
## sentence-case text, a fixed spacing scale (8 / 16 / 24) and a clear size hierarchy.

const BG := Color(0.075, 0.08, 0.085, 0.97)
const SURFACE := Color(0.11, 0.115, 0.12)
const SURFACE_HI := Color(0.16, 0.165, 0.17)
const LINE := Color(0.22, 0.225, 0.23)
const TEXT := Color(0.91, 0.9, 0.88)
const MUTED := Color(0.58, 0.58, 0.57)
const ACCENT := Color(0.85, 0.64, 0.25)
const ACCENT_DARK := Color(0.16, 0.12, 0.05)
const DANGER := Color(0.82, 0.3, 0.26)

const S_TITLE := 34
const S_HEAD := 22
const S_BODY := 16
const S_SMALL := 13

const MODE_RU := {
	"TRAINING RIG": "Полигон",
	"1V1 DUEL": "Дуэль 1 на 1",
	"TEAM DEATHMATCH": "Командный бой",
	"BOMB DEFUSAL": "Закладка бомбы",
	"ONLINE TDM": "Командный бой (сеть)",
	"ONLINE RIG": "Полигон (сеть)",
}
const MAP_RU := {
	"TRAINING RIG": "Полигон",
	"WAREHOUSE": "Склад",
	"URBAN BLOCK": "Городской квартал",
	"INDUSTRIAL YARD": "Промзона",
	"VALLEY OUTPOST": "Лесной форпост",
}


static func box(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, pad_h: int = 16, pad_v: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s


static func make_theme() -> Theme:
	var th := Theme.new()
	th.set_stylebox("normal", "Button", box(SURFACE, LINE, 1))
	th.set_stylebox("hover", "Button", box(SURFACE_HI, MUTED, 1))
	th.set_stylebox("pressed", "Button", box(ACCENT, ACCENT, 1))
	th.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), ACCENT, 1))
	th.set_stylebox("disabled", "Button", box(Color(0.08, 0.085, 0.09), Color(0.15, 0.155, 0.16), 1))
	th.set_color("font_color", "Button", TEXT)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color(0.06, 0.05, 0.03))
	th.set_color("font_disabled_color", "Button", Color(0.4, 0.4, 0.4))
	th.set_font_size("font_size", "Button", S_BODY)
	th.set_font_size("font_size", "Label", S_BODY)
	th.set_color("font_color", "Label", TEXT)
	var none := box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4, 6)
	for st in ["normal", "pressed", "hover", "hover_pressed", "focus", "disabled"]:
		th.set_stylebox(st, "CheckBox", none)
	for c in ["font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		th.set_color(c, "CheckBox", TEXT)
	th.set_font_size("font_size", "CheckBox", S_BODY)
	th.set_color("font_color", "CheckBox", TEXT)
	th.set_font_size("font_size", "LineEdit", S_BODY)
	th.set_color("font_color", "LineEdit", TEXT)
	th.set_stylebox("normal", "LineEdit", box(Color(0.05, 0.055, 0.06), LINE, 1, 10, 8))
	th.set_stylebox("focus", "LineEdit", box(Color(0.05, 0.055, 0.06), ACCENT, 1, 10, 8))
	th.set_stylebox("normal", "OptionButton", box(SURFACE, LINE, 1))
	th.set_stylebox("hover", "OptionButton", box(SURFACE_HI, MUTED, 1))
	th.set_stylebox("pressed", "OptionButton", box(SURFACE_HI, ACCENT, 1))
	th.set_font_size("font_size", "OptionButton", S_BODY)
	th.set_stylebox("panel", "PopupMenu", box(SURFACE, LINE, 1, 8, 6))
	th.set_stylebox("hover", "PopupMenu", box(SURFACE_HI))
	th.set_font_size("font_size", "PopupMenu", S_BODY)
	th.set_stylebox("panel", "PanelContainer", box(BG, LINE, 1, 24, 24))
	# slider: thin track, square handle
	th.set_stylebox("slider", "HSlider", box(LINE, LINE, 0, 0, 2))
	th.set_stylebox("grabber_area", "HSlider", box(ACCENT, ACCENT, 0, 0, 2))
	th.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, ACCENT, 0, 0, 2))
	var grab := GradientTexture2D.new()
	grab.width = 14
	grab.height = 14
	var g := Gradient.new()
	g.set_color(0, TEXT)
	g.set_color(1, TEXT)
	grab.gradient = g
	th.set_icon("grabber", "HSlider", grab)
	th.set_icon("grabber_highlight", "HSlider", grab)
	th.set_constant("separation", "VBoxContainer", 8)
	th.set_constant("separation", "HBoxContainer", 8)
	th.set_stylebox("separator", "HSeparator", StyleBoxLine.new())
	return th


static func label(text: String, size: int = S_BODY, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func heading(text: String) -> Label:
	return label(text, S_HEAD)


static func caption(text: String) -> Label:
	var l := label(text, S_SMALL, MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if primary:
		b.add_theme_stylebox_override("normal", box(ACCENT, ACCENT, 1, 24, 14))
		b.add_theme_stylebox_override("hover", box(ACCENT.lightened(0.15), ACCENT.lightened(0.15), 1, 24, 14))
		b.add_theme_stylebox_override("pressed", box(ACCENT.darkened(0.2), ACCENT, 1, 24, 14))
		b.add_theme_color_override("font_color", Color(0.07, 0.05, 0.02))
		b.add_theme_color_override("font_hover_color", Color(0.07, 0.05, 0.02))
		b.add_theme_font_size_override("font_size", S_HEAD)
	b.pressed.connect(cb)
	b.pressed.connect(func(): Sfx.play_ui("ui_click", -6.0))
	b.mouse_entered.connect(func(): Sfx.play_ui("ui_hover", -14.0))
	return b


## A list entry that shows a selection bar on the left, like a plain menu row.
static func choice(text: String, selected: bool, cb: Callable) -> Button:
	var b := button(text, cb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var n := box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 16, 10)
	var h := box(SURFACE_HI, Color(0, 0, 0, 0), 0, 16, 10)
	if selected:
		n = box(SURFACE_HI, ACCENT, 0, 16, 10)
		n.border_width_left = 3
		h = n
		b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	return b


static func stepper(value_text: Callable, minus: Callable, plus: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var lab := label(value_text.call())
	lab.custom_minimum_size = Vector2(120, 0)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var m := button("-", func(): minus.call(); lab.text = value_text.call())
	var p := button("+", func(): plus.call(); lab.text = value_text.call())
	m.custom_minimum_size = Vector2(40, 0)
	p.custom_minimum_size = Vector2(40, 0)
	h.add_child(m)
	h.add_child(lab)
	h.add_child(p)
	return h


static func slider_row(text: String, mn: float, mx: float, val: float, cb: Callable, fmt: String = "%.2f") -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l := label(text)
	l.custom_minimum_size = Vector2(230, 0)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = (mx - mn) / 200.0
	s.value = val
	s.custom_minimum_size = Vector2(220, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	var v := label(fmt % val, S_BODY, MUTED)
	v.custom_minimum_size = Vector2(56, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(x):
		cb.call(x)
		v.text = fmt % x)
	h.add_child(v)
	return h


static func check(text: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(cb)
	c.toggled.connect(func(_x): Sfx.play_ui("ui_click", -8.0))
	return c


static func field(caption_text: String, edit: LineEdit) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.add_child(caption(caption_text))
	v.add_child(edit)
	return v


static func rule() -> HSeparator:
	var s := HSeparator.new()
	var sl := StyleBoxLine.new()
	sl.color = LINE
	sl.thickness = 1
	s.add_theme_stylebox_override("separator", sl)
	s.add_theme_constant_override("separation", 16)
	return s


static func panel(w: float = 0.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(BG, LINE, 1, 24, 24))
	if w > 0.0:
		p.custom_minimum_size = Vector2(w, 0)
	return p
