shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 xray_color : source_color = vec4(0.18, 0.92, 1.0, 0.88);

void fragment() {
	float pulse = 0.82 + 0.18 * sin(TIME * 7.0);
	ALBEDO = xray_color.rgb * pulse;
	EMISSION = xray_color.rgb * 1.8 * pulse;
	ALPHA = xray_color.a;
}
