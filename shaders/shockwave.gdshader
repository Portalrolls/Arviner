shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color : source_color = vec4(1.0, 0.7, 0.4, 1.0);

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.5);
	float a = fres * (1.0 - progress) * (1.0 - progress);
	ALBEDO = color.rgb * a * 1.8;
	ALPHA = a;
}
