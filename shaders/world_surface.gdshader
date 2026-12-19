shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 concrete_tint : source_color = vec4(0.28, 0.30, 0.29, 1.0);
uniform float roughness_base : hint_range(0.1, 1.0) = 0.88;
uniform float grain_scale : hint_range(2.0, 180.0) = 72.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * grain_scale);
	float grain = hash(cell) * 0.055;
	float pores = smoothstep(0.78, 0.98, hash(cell * 1.73));
	ALBEDO = concrete_tint.rgb * (0.91 + grain - pores * 0.08);
	ROUGHNESS = clamp(roughness_base + grain * 0.6, 0.1, 1.0);
	METALLIC = 0.025;
}
