shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.12, 0.14, 0.15, 1.0);
uniform float brushed_metal : hint_range(0.0, 1.0) = 0.82;
uniform float surface_roughness : hint_range(0.04, 1.0) = 0.24;
uniform float edge_reflection : hint_range(0.0, 2.0) = 0.42;

void fragment() {
	float fine = sin(UV.y * 1800.0 + UV.x * 240.0) * 0.012;
	ALBEDO = base_color.rgb + fine;
	METALLIC = brushed_metal;
	ROUGHNESS = surface_roughness + abs(fine) * 2.0;
	SPECULAR = 0.9;
	CLEARCOAT = edge_reflection;
	CLEARCOAT_GLOSS = 0.92;
}
