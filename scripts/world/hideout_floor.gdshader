shader_type spatial;
render_mode cull_disabled;

// (12-05) 은신처 바닥: 선명한 돌 타일(4m마다) + 넓은 얼룩(반복이 안 보이게) + 벽 밖은 어둡게
uniform sampler2D tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 center = vec3(17.0, 0.0, 17.0);
uniform float tile_m = 6.5;
uniform float r_in = 13.0;
uniform float r_out = 17.0;
uniform vec4 tint : source_color = vec4(0.82, 0.88, 1.0, 1.0);

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 c = texture(tile, p / tile_m).rgb;
	float n = noise(p / 7.0) * 0.6 + noise(p / 2.6) * 0.4;
	c *= mix(0.82, 1.1, n);
	float d = length(p - center.xz);
	c *= 1.0 - smoothstep(r_in, r_out, d) * 0.88;
	ALBEDO = c * tint.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
