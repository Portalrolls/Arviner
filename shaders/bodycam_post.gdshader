shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float barrel : hint_range(0.0, 0.3) = 0.07;
uniform float chroma : hint_range(0.0, 0.01) = 0.0011;
uniform float vignette : hint_range(0.0, 1.0) = 0.32;
uniform float grain : hint_range(0.0, 0.1) = 0.018;
uniform float sharpen : hint_range(0.0, 1.5) = 0.3;
uniform float codec : hint_range(0.0, 1.0) = 0.04;
uniform float bloom_amt : hint_range(0.0, 1.0) = 0.35;
uniform float saturation : hint_range(0.0, 2.0) = 0.94;
uniform float contrast : hint_range(0.5, 1.5) = 1.06;
// dynamic state
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float low_health : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float xray : hint_range(0.0, 1.0) = 0.0;
uniform float blur : hint_range(0.0, 6.0) = 0.0;
uniform float shake : hint_range(0.0, 1.0) = 0.0;
uniform float pulse = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 fetch(vec2 uv, float lod) {
	return textureLod(screen_texture, clamp(uv, vec2(0.002), vec2(0.998)), lod).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 c = uv * 2.0 - 1.0;
	float r2 = dot(c, c);
	vec2 warped = c * (1.0 + barrel * r2);
	vec2 suv = warped * 0.5 + 0.5;
	// h264-like macroblock smearing: snap UV to 8px blocks in fast motion / dark areas
	vec2 blk = floor(suv / (px * 8.0)) * px * 8.0 + px * 4.0;
	suv = mix(suv, blk, codec * (0.2 + shake * 0.8) * step(0.8, hash21(floor(suv / (px * 16.0)) + floor(TIME * 3.0))));
	suv += (vec2(hash21(vec2(TIME, 1.0)), hash21(vec2(TIME, 2.0))) - 0.5) * 0.004 * shake;
	vec2 dir = normalize(c + vec2(1e-5)) * chroma * (0.4 + r2) * (1.0 + damage * 2.0);
	float lod = blur;
	vec3 col;
	col.r = fetch(suv + dir, lod).r;
	col.g = fetch(suv, lod).g;
	col.b = fetch(suv - dir, lod).b;
	// bloom: bright areas bleed (overexposed bodycam sky and lamps)
	vec3 bl = fetch(suv, 4.0) * 0.5 + fetch(suv, 5.0) * 0.5;
	col += max(bl - vec3(0.55), vec3(0.0)) * bloom_amt * 2.2;
	// unsharp mask: keeps the image crisp
	vec3 nb = (fetch(suv + vec2(px.x, 0.0), lod) + fetch(suv - vec2(px.x, 0.0), lod) + fetch(suv + vec2(0.0, px.y), lod) + fetch(suv - vec2(0.0, px.y), lod)) * 0.25;
	col += (col - nb) * sharpen;
	// grade
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	float sat = saturation * (1.0 - low_health * 0.55 - damage * 0.25);
	col = mix(vec3(lum), col, sat);
	col = (col - 0.5) * contrast + 0.5;
	// x-ray vision: cold edge-lit monochrome
	if (xray > 0.001) {
		float e = length(col - nb) * 7.0;
		vec3 xr = vec3(0.04, 0.2, 0.28) * (0.35 + lum) + vec3(0.2, 0.9, 1.0) * e;
		col = mix(col, xr, xray * 0.55);
	}
	// vignette
	float vig = smoothstep(1.35, 0.25, r2);
	col *= mix(1.0 - vignette, 1.0, vig);
	// damage + low health red vignette
	float edge = smoothstep(0.25, 1.5, r2);
	float p = 0.5 + 0.5 * sin(pulse);
	col = mix(col, vec3(0.45, 0.0, 0.0), clamp(edge * (damage * 0.85 + low_health * (0.35 + 0.25 * p)), 0.0, 0.9));
	// sensor noise (stronger in dark areas)
	float g = hash21(floor(uv / px) + floor(TIME * 24.0)) - 0.5;
	col += g * grain * (1.4 - lum);
	col = mix(col, vec3(1.0), flash);
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
