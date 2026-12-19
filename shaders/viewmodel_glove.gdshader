shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 glove_color : source_color = vec4(0.045, 0.06, 0.055, 1.0);

void fragment() {
	float grain = sin(UV.x * 540.0) * sin(UV.y * 620.0) * 0.012;
	ALBEDO = glove_color.rgb + grain;
	ROUGHNESS = 0.92;
	METALLIC = 0.025;
}
