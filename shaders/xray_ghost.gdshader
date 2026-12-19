shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never;

uniform vec4 glow : source_color = vec4(0.1, 0.75, 1.0, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float scan_speed = 0.6;

void fragment() {
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float scan = 0.5 + 0.5 * sin(wpos.y * 38.0 - TIME * 5.0 * scan_speed);
	float a = (0.07 + fres * 0.5 + scan * 0.05) * fade;
	ALBEDO = glow.rgb * (0.6 + fres);
	ALPHA = clamp(a, 0.0, 0.8);
}
