extends CanvasLayer

@export var enabled := true
@export_range(0.0, 0.08) var distortion := 0.018
@export_range(0.0, 0.012) var chromatic := 0.002

var effect: ColorRect
var shader_material: ShaderMaterial

func _ready() -> void:
	layer = 20
	effect = ColorRect.new()
	effect.name = "LensPostProcess"
	effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shader_material = ShaderMaterial.new()
	shader_material.shader = load("res://shaders/bodycam_post.gdshader")
	shader_material.set_shader_parameter("barrel_distortion", distortion)
	shader_material.set_shader_parameter("chromatic_aberration", chromatic)
	effect.material = shader_material
	add_child(effect)

func set_effect_enabled(value: bool) -> void:
	enabled = value
	if is_instance_valid(effect):
		effect.visible = enabled
