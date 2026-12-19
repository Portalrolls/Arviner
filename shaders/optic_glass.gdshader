shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.35, 0.65, 0.55, 1.0);
uniform vec4 dot_color : source_color = vec4(1.0, 0.04, 0.02, 1.0);
uniform float dot_radius = 0.0011;
uniform float parallax = 0.012;
varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	vec3 view_w = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 L = normalize((inverse(MODEL_MATRIX) * vec4(view_w, 0.0)).xyz);
	float facing = clamp(abs(L.z), 0.0, 1.0);
	float fres = pow(1.0 - facing, 3.0);
	vec2 off = L.xy / max(abs(L.z), 0.25) * parallax;
	float d = length(lpos.xy - off);
	float dot_m = smoothstep(dot_radius * 1.6, dot_radius * 0.6, d);
	float glow = smoothstep(dot_radius * 6.0, 0.0, d) * 0.35;
	// anti-reflective coating sheen: purple at grazing, green head-on
	vec3 coat = mix(vec3(0.05, 0.35, 0.18), vec3(0.45, 0.1, 0.6), fres);
	ALBEDO = tint.rgb * 0.15 + coat * 0.25;
	METALLIC = 0.0;
	ROUGHNESS = 0.02;
	SPECULAR = 1.0;
	EMISSION = coat * (0.25 + fres * 1.2) + dot_color.rgb * (dot_m * 9.0 + glow);
	ALPHA = clamp(0.07 + fres * 0.45 + dot_m + glow * 0.6, 0.0, 1.0);
}
