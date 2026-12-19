shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert;

uniform vec4 bone_color : source_color = vec4(0.92, 0.9, 0.82, 1.0);
uniform vec4 hurt_color : source_color = vec4(1.0, 0.06, 0.04, 1.0);
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
	vec3 base = mix(bone_color.rgb, hurt_color.rgb, hurt);
	ALBEDO = base * 0.55;
	ROUGHNESS = 0.5;
	EMISSION = base * (0.55 + fres * 1.1 + hurt * (1.2 + 0.8 * sin(TIME * 18.0)));
	ALPHA = fade;
}
