shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec4 glass_tint : source_color = vec4(0.18, 0.28, 0.3, 1.0);
uniform float reflection_strength : hint_range(0.0, 2.0) = 0.8;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
	ALBEDO = glass_tint.rgb * (0.72 + fresnel * 0.55);
	METALLIC = 0.72;
	ROUGHNESS = 0.075;
	SPECULAR = 1.0;
	EMISSION = glass_tint.rgb * fresnel * reflection_strength;
	ALPHA = 0.32 + fresnel * 0.48;
}
