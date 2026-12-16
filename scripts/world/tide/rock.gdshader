shader_type spatial;
// 바위·돌기둥·나무 줄기: 2단 명암 + 윗면 이끼
#include "noise.gdshaderinc"
uniform vec3 col_a : source_color = vec3(0.62, 0.64, 0.7);
uniform vec3 col_b : source_color = vec3(0.44, 0.46, 0.56);
uniform vec3 moss : source_color = vec3(0.42, 0.68, 0.26);
uniform float moss_amt = 0.6;
varying vec3 wn;
varying vec3 wp;

void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(wn);
	float k = t_fbm(wp.xz * 1.4 + wp.y * 0.9);
	vec3 c = mix(col_b, col_a, smoothstep(0.4, 0.55, k));
	c = mix(c, col_a * 1.12, smoothstep(0.55, 0.8, n.y) * 0.6);
	float m = smoothstep(0.62 - moss_amt * 0.25, 0.8, n.y + (k - 0.5) * 0.5) * moss_amt;
	c = mix(c, moss, clamp(m, 0.0, 1.0));
	c = mix(c, col_b * 0.75, (1.0 - smoothstep(-0.2, 0.35, wp.y)) * 0.5 * (1.0 - m));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.02, 0.06, ndl) * 0.7 + smoothstep(0.5, 0.6, ndl) * 0.3;
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
}
