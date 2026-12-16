shader_type spatial;
// 시간의 탑 벽: 옆면은 벽돌, 윗면은 어두운 돌
#include "noise.gdshaderinc"
uniform vec3 brick_a : source_color = vec3(0.36, 0.4, 0.52);
uniform vec3 brick_b : source_color = vec3(0.27, 0.3, 0.42);
uniform vec3 mortar : source_color = vec3(0.12, 0.14, 0.22);
uniform vec3 top : source_color = vec3(0.17, 0.2, 0.29);
varying vec3 wn;
varying vec3 wp;

void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 c;
	if (n.y > 0.5) {
		c = top * (0.9 + 0.2 * t_fbm(wp.xz * 0.9));
	} else {
		float u = wp.x + wp.z;
		float v = wp.y / 0.48;
		u = u / 0.96 + step(1.0, mod(floor(v), 2.0)) * 0.5;
		vec2 id = vec2(floor(u), floor(v));
		vec2 f = vec2(fract(u), fract(v));
		c = mix(brick_a, brick_b, t_hash(id));
		c *= 0.9 + 0.2 * t_noise(wp.xz * 2.0 + wp.y * 3.0);
		float e = min(min(f.x, 1.0 - f.x) * 2.0, min(f.y, 1.0 - f.y));
		c = mix(mortar, c, smoothstep(0.04, 0.1, e));
		c *= mix(0.62, 1.0, smoothstep(0.0, 1.4, wp.y));
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
