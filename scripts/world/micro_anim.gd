class_name MicroAnim
extends Node3D
## Tiny ambient animations so the world never feels frozen.
enum Mode { SPIN, SWAY, FLICKER, BOB, BLINK }

var mode := Mode.SPIN
var speed := 1.0
var amp := 1.0
var axis := Vector3.UP
var light: Light3D
var emissive: StandardMaterial3D
var base_energy := 1.0
var base_emit := 1.0
var _t := randf() * 100.0
var _base_rot := Vector3.ZERO
var _base_pos := Vector3.ZERO
var _fl := 1.0
var _fl_t := 0.0


func _ready() -> void:
	_base_rot = rotation
	_base_pos = position


func _process(delta: float) -> void:
	_t += delta * speed
	match mode:
		Mode.SPIN:
			rotate_object_local(axis, delta * speed * amp)
		Mode.SWAY:
			rotation = _base_rot + Vector3(sin(_t * 0.9) * 0.05, 0, sin(_t * 0.65 + 1.3) * 0.07) * amp
		Mode.BOB:
			position = _base_pos + Vector3(0, sin(_t) * 0.04 * amp, 0)
		Mode.FLICKER, Mode.BLINK:
			_fl_t -= delta
			if _fl_t <= 0.0:
				if mode == Mode.FLICKER:
					if randf() < 0.07:
						_fl = randf_range(0.05, 0.5)
						_fl_t = randf_range(0.02, 0.12)
					else:
						_fl = randf_range(0.93, 1.0)
						_fl_t = randf_range(0.05, 0.4)
				else:
					_fl = 0.0 if _fl > 0.5 else 1.0
					_fl_t = 0.6 / speed
			if light:
				light.light_energy = base_energy * _fl
			if emissive:
				emissive.emission_energy_multiplier = base_emit * _fl
