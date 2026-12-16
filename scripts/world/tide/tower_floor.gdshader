shader_type spatial;
// 시간의 탑 바닥: 큰 돌판, 줄눈, 물이끼 얼룩, 가끔 빛나는 룬 돌판
#include "noise.gdshaderinc"
uniform vec3 col_a : source_color = vec3(0.4, 0.46, 0.56);
uniform vec3 col_b : source_color = vec3(0.3, 0.35, 0.46);
uniform vec3 grout : source_color = vec3(0.13, 0.16, 0.24);
uniform vec3 moss : source_color = vec3(0.2, 0.44, 0.4);
uniform vec3 rune : source_color = vec3(0.3, 0.85, 1.0);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 t = p / 2.0;
	t.x += step(1.0, mod(floor(t.y), 2.0)) * 0.5;
	vec2 id = floor(t);
	vec2 f = fract(t);
	float h = t_hash(id);
	vec3 c = mix(col_a, col_b, h);
	c *= 0.9 + 0.2 * t_fbm(p * 1.3);
	float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	c = mix(c, c * 1.15, smoothstep(0.1, 0.03, e) * step(0.03, e));
	c = mix(grout, c, smoothstep(0.012, 0.03, e));
	c = mix(c, moss, smoothstep(0.6, 0.74, t_fbm(p * 0.33 + 3.0)) * 0.4);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (h > 0.972) {
		float cross = max(smoothstep(0.07, 0.04, abs(f.x - 0.5)) * smoothstep(0.32, 0.28, abs(f.y - 0.5)),
			smoothstep(0.07, 0.04, abs(f.y - 0.5)) * smoothstep(0.32, 0.28, abs(f.x - 0.5)));
		EMISSION = rune * cross * (0.32 + 0.2 * sin(TIME * 1.4 + h * 40.0));
	}
}
