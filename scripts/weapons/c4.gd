class_name C4
extends Node3D
## Planted charge: putty bricks, control box with 7-segment timer, blinking LED, accelerating beeps.

signal detonated

var fuse := 40.0
var total := 40.0
var active := false
var defused := false
var _beep_t := 0.0
var _led: MeshInstance3D
var _led_mat: StandardMaterial3D
var _light: OmniLight3D
var _digits: Label3D
var _flash := 0.0


func _ready() -> void:
	var olive := Gfx.pbr("concrete", 0.4, Color(0.62, 0.6, 0.48), 0.0, 0.9)
	var black := Gfx.flat(Color(0.05, 0.05, 0.055), 0.2, 0.5)
	var strap := Gfx.flat(Color(0.03, 0.03, 0.03), 0.0, 0.9)
	for i in 4:
		var b := Gfx.box(self, Vector3(-0.1 + i * 0.07, 0.03, 0.0), Vector3(0.065, 0.055, 0.14), olive, 0.006)
	Gfx.box(self, Vector3(0.0, 0.032, 0.0), Vector3(0.3, 0.012, 0.03), strap, 0.002)
	Gfx.box(self, Vector3(0.0, 0.032, 0.05), Vector3(0.3, 0.012, 0.02), strap, 0.002)
	var cb := Gfx.box(self, Vector3(0.0, 0.085, 0.0), Vector3(0.2, 0.05, 0.1), black, 0.006)
	# display
	Gfx.box(self, Vector3(-0.03, 0.112, 0.0), Vector3(0.11, 0.004, 0.06), Gfx.flat(Color(0.02, 0.05, 0.02), 0.0, 0.2), 0.001)
	_digits = Label3D.new()
	_digits.text = "00:40"
	_digits.font_size = 64
	_digits.pixel_size = 0.0007
	_digits.modulate = Color(1.0, 0.15, 0.1)
	_digits.outline_size = 0
	_digits.shaded = false
	_digits.no_depth_test = false
	_digits.position = Vector3(-0.03, 0.116, 0.0)
	_digits.rotation_degrees = Vector3(-90, 0, 0)
	add_child(_digits)
	_led_mat = Gfx.flat(Color(0.2, 0.0, 0.0), 0.0, 0.4, Color(1, 0.05, 0.02), 0.0)
	_led_mat = _led_mat.duplicate()
	_led = Gfx.sphere(self, Vector3(0.07, 0.115, 0.0), 0.014, _led_mat)
	# antenna + wires
	Gfx.cyl_y(self, Vector3(0.085, 0.16, -0.035), 0.003, 0.002, 0.14, black, 6)
	for i in 3:
		var w := Gfx.cyl_y(self, Vector3(-0.1 + i * 0.1, 0.06, 0.07), 0.004, 0.004, 0.08, Gfx.flat([Color(0.8, 0.1, 0.1), Color(0.1, 0.3, 0.8), Color(0.9, 0.8, 0.1)][i], 0.0, 0.6), 6)
		w.rotation_degrees = Vector3(70, 0, 0)
	_light = OmniLight3D.new()
	_light.light_color = Color(1, 0.1, 0.05)
	_light.light_energy = 0.0
	_light.omni_range = 5.0
	_light.position = Vector3(0.07, 0.2, 0)
	add_child(_light)
	Sfx.play_at("c4_plant", global_position, 2.0, 0.0, 40.0, 6.0)


func arm(seconds: float) -> void:
	fuse = seconds
	total = seconds
	active = true


func defuse() -> void:
	active = false
	defused = true
	_digits.modulate = Color(0.2, 1.0, 0.3)
	_digits.text = "SAFE"
	_led_mat.albedo_color = Color(0.0, 0.8, 0.1)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.1, 1.0, 0.2)
	_led_mat.emission_energy_multiplier = 3.0
	_light.light_color = Color(0.1, 1, 0.2)
	_light.light_energy = 1.0
	Sfx.play_at("c4_defuse", global_position, 3.0, 0.0, 40.0, 6.0)


func _process(delta: float) -> void:
	if not active:
		return
	fuse -= delta
	_digits.text = "%02d:%02d" % [maxi(int(fuse) / 60, 0), maxi(int(fuse) % 60, 0)] if fuse > 0 else "00:00"
	_beep_t -= delta
	if _beep_t <= 0.0:
		var k := clampf(fuse / total, 0.0, 1.0)
		_beep_t = lerpf(0.1, 1.0, k * k) + 0.05
		_flash = 1.0
		Sfx.play_at("c4_beep", global_position, 5.0 if fuse > 10.0 else 8.0, 0.0, 70.0, 8.0)
	_flash = maxf(0.0, _flash - delta * 8.0)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(1, 0.05, 0.02)
	_led_mat.emission_energy_multiplier = _flash * 6.0
	_light.light_energy = _flash * 1.6
	if fuse <= 0.0:
		active = false
		detonated.emit()
