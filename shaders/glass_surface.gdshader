shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled, specular_schlick_ggx;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform vec4 glass_tint : source_color = vec4(0.72, 0.86, 0.94, 0.34);
uniform float refraction_strength : hint_range(0.0, 0.04) = 0.012;
uniform float surface_roughness : hint_range(0.0, 0.4) = 0.045;

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(abs(dot(n, normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 5.0);
	vec2 offset = n.xy * refraction_strength * (0.35 + fresnel);
	vec3 refracted = texture(screen_texture, SCREEN_UV + offset).rgb;
	ALBEDO = mix(refracted, glass_tint.rgb, 0.12 + fresnel * 0.24);
	ALPHA = clamp(glass_tint.a + fresnel * 0.3, 0.0, 0.78);
	ROUGHNESS = surface_roughness;
	METALLIC = 0.0;
	SPECULAR = 0.95;
	EMISSION = glass_tint.rgb * fresnel * 0.035;
}
