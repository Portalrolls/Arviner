extends Node
## Sound bank + positional playback + global deafening effect.

const NAMES := ["shot_carbine", "shot_pistol", "shot_shotgun", "shotgun_pump", "mag_out", "mag_in", "bolt_rack",
	"empty_click", "shell_drop", "swish", "stab", "punch", "flesh_hit", "hit_tick", "headshot_tick",
	"impact_concrete", "impact_metal", "impact_wood", "whiz", "step_0", "step_1", "step_2", "step_3",
	"explosion", "grenade_pin", "grenade_bounce", "bandage_rip", "bandage_wrap", "tinnitus", "ambience_hum",
	"ambience_wind", "ambience_rain", "heartbeat", "ui_click", "ui_hover", "draw", "c4_beep", "c4_plant", "c4_defuse", "round_start"]
var streams := {}
var _filter: AudioEffectLowPassFilter
var _bus_idx := 0
var _deaf := 0.0
var _ring: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		var p := "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(p):
			streams[n] = load(p)
	AudioServer.add_bus()
	_bus_idx = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_bus_idx, "SFX")
	AudioServer.set_bus_send(_bus_idx, "Master")
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = 20500
	AudioServer.add_bus_effect(_bus_idx, _filter)
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.55
	rev.damping = 0.6
	rev.wet = 0.12
	rev.dry = 1.0
	AudioServer.add_bus_effect(_bus_idx, rev)
	_ring = AudioStreamPlayer.new()
	_ring.bus = "SFX"
	_ring.stream = streams.get("tinnitus")
	add_child(_ring)


func _process(delta: float) -> void:
	if _deaf > 0.0:
		_deaf = maxf(0.0, _deaf - delta)
		var k := clampf(_deaf / 3.0, 0.0, 1.0)
		_filter.cutoff_hz = lerpf(20500.0, 650.0, k * k)
		_ring.volume_db = linear_to_db(maxf(k, 0.001)) - 10.0
	elif _filter.cutoff_hz < 20000.0:
		_filter.cutoff_hz = 20500.0
		_ring.stop()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(SessionState.master_volume, 0.0001)))


func deafen(seconds: float) -> void:
	if seconds > _deaf:
		_deaf = seconds
		if not _ring.playing:
			_ring.play()


func play_ui(sound: String, volume_db: float = 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = streams.get(sound)
	if p.stream == null:
		p.queue_free()
		return
	p.volume_db = volume_db
	p.bus = "SFX"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func play_at(sound: String, pos: Vector3, volume_db: float = 0.0, pitch_var: float = 0.05, max_dist: float = 60.0, unit: float = 6.0) -> AudioStreamPlayer3D:
	var s: AudioStream = streams.get(sound)
	if s == null:
		return null
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = "SFX"
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.max_distance = max_dist
	p.unit_size = unit
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p


func play_on(parent: Node3D, sound: String, volume_db: float = 0.0, pitch_var: float = 0.04) -> void:
	var s: AudioStream = streams.get(sound)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = "SFX"
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.unit_size = 4.0
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func loop_stream(sound: String) -> AudioStream:
	var s: AudioStreamWAV = streams.get(sound)
	if s == null:
		return null
	var d: AudioStreamWAV = s.duplicate()
	d.loop_mode = AudioStreamWAV.LOOP_FORWARD
	d.loop_begin = 0
	d.loop_end = d.data.size() / 2
	return d
