shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 hot_color : source_color = vec4(1.0, 0.42, 0.12, 0.85);
uniform float age : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float edge = smoothstep(0.0, 0.9, 1.0 - UV.y);
	ALBEDO = hot_color.rgb;
	EMISSION = hot_color.rgb * (2.5 * (1.0 - age));
	ALPHA = hot_color.a * edge * (1.0 - age);
}
