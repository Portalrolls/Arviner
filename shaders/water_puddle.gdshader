shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.02, 0.03, 0.035, 1.0);
uniform float ripple_speed = 0.8;
uniform float rain = 0.0;
varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec2 ripple_normal(vec2 uv, float t) {
	vec2 n = vec2(0.0);
	vec2 id = floor(uv * 6.0);
	vec2 f = fract(uv * 6.0) - 0.5;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 cell = id + o;
			float h = hash(cell);
			float ph = fract(t * (0.4 + h * 0.3) + h * 7.0);
			vec2 d = f - o - (vec2(hash(cell + 3.1), hash(cell + 9.7)) - 0.5) * 0.7;
			float dist = length(d);
			float ring = sin((dist - ph * 0.9) * 38.0) * smoothstep(0.9, 0.0, ph) * smoothstep(0.0, 0.1, ph * 0.9 - dist + 0.08) * smoothstep(0.35, 0.0, abs(dist - ph * 0.9));
			n += normalize(d + 1e-5) * ring;
		}
	}
	return n * rain;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 rn = ripple_normal(wp.xz, TIME * ripple_speed);
	vec2 slow = vec2(sin(wp.x * 2.0 + TIME * 0.4), cos(wp.z * 2.3 + TIME * 0.33)) * 0.012;
	NORMAL = normalize(NORMAL + vec3(rn.x + slow.x, 0.0, rn.y + slow.y) * 0.5);
	float edge = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x) * smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.8, UV.y);
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.02;
	METALLIC = 0.0;
	SPECULAR = 1.0;
	ALPHA = 0.88 * edge;
}
