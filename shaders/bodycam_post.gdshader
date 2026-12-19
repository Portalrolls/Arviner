shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float barrel_distortion : hint_range(0.0, 0.08) = 0.018;
uniform float chromatic_aberration : hint_range(0.0, 0.012) = 0.002;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.38;
uniform float grain_strength : hint_range(0.0, 0.12) = 0.028;
uniform float scanline_strength : hint_range(0.0, 0.08) = 0.012;
uniform float time_scale = 1.0;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

void fragment() {
    vec2 uv = SCREEN_UV;
    vec2 centered = uv * 2.0 - 1.0;
    float radius2 = dot(centered, centered);
    vec2 warped = centered * (1.0 + barrel_distortion * radius2);
    vec2 sample_uv = warped * 0.5 + 0.5;
    vec2 radial = normalize(centered + vec2(0.00001)) * chromatic_aberration * radius2;

    float red = texture(screen_texture, clamp(sample_uv + radial, vec2(0.001), vec2(0.999))).r;
    float green = texture(screen_texture, clamp(sample_uv, vec2(0.001), vec2(0.999))).g;
    float blue = texture(screen_texture, clamp(sample_uv - radial, vec2(0.001), vec2(0.999))).b;
    vec3 color = vec3(red, green, blue);

    float vignette = smoothstep(1.25, 0.18, radius2);
    color *= mix(1.0 - vignette_strength, 1.0, vignette);

    float grain = hash21(floor(uv * vec2(1920.0, 1080.0)) + TIME * time_scale) - 0.5;
    color += grain * grain_strength;
    float scanline = sin(uv.y * 1080.0 * 3.14159) * scanline_strength;
    color -= scanline;

    COLOR = vec4(max(color, vec3(0.0)), 1.0);
}
