shader_type spatial;
// 손으로 칠한 듯한 풀밭·흙길·모래
#include "noise.gdshaderinc"
uniform vec3 g_light : source_color = vec3(0.5, 0.7, 0.3);
uniform vec3 g_mid : source_color = vec3(0.32, 0.58, 0.29);
uniform vec3 g_dark : source_color = vec3(0.19, 0.43, 0.3);
uniform vec3 dirt_a : source_color = vec3(0.72, 0.56, 0.37);
uniform vec3 dirt_b : source_color = vec3(0.58, 0.43, 0.3);
uniform vec3 sand : source_color = vec3(0.86, 0.77, 0.56);
uniform vec3 sand_wet : source_color = vec3(0.62, 0.58, 0.46);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = t_fbm(p * 0.16);
	float n2 = t_fbm(p * 0.5 + 7.3);
	float n3 = t_noise(p * 2.4);
	vec3 col = g_mid;
	col = mix(col, g_light, smoothstep(0.47, 0.56, n1));
	col = mix(col, g_dark, smoothstep(0.56, 0.63, n2) * 0.85);
	col *= 0.95 + 0.1 * smoothstep(0.42, 0.58, n3);
	// 흙길 (남북으로 구불구불) + 가운데 공터
	float pc = 2.2 * sin(p.y * 0.22 + 0.6) + 0.8 * sin(p.y * 0.55);
	float pd = abs(p.x - pc) + (t_fbm(p * 0.9) - 0.5) * 1.5;
	float path = 1.0 - smoothstep(0.8, 1.5, pd);
	float cd = length(p - vec2(0.0, -0.5)) + (t_fbm(p * 0.7 + 3.0) - 0.5) * 2.4;
	float clearing = 1.0 - smoothstep(3.4, 4.8, cd);
	float d = max(path, clearing * 0.9);
	vec3 dc = mix(dirt_a, dirt_b, smoothstep(0.42, 0.6, t_fbm(p * 1.3 + 11.0)));
	dc *= 0.96 + 0.08 * smoothstep(0.5, 0.7, t_noise(p * 5.0));
	float edge = smoothstep(0.1, 0.45, d) * (1.0 - smoothstep(0.45, 0.8, d));
	col = mix(col, dc, smoothstep(0.3, 0.6, d));
	col = mix(col, g_dark * 0.9, edge * 0.55);
	// 해변
	float r = length(p) - t_shore_r(p) + (t_fbm(p * 0.8 + 5.0) - 0.5) * 1.2;
	float beach = smoothstep(-1.3, -0.5, r);
	vec3 sc = mix(sand, sand * 0.93, smoothstep(0.45, 0.6, t_fbm(p * 1.1)));
	sc = mix(sc, sand_wet, smoothstep(0.9, 1.7, r));
	col = mix(col, g_dark * 0.92, smoothstep(-2.0, -1.2, r) * (1.0 - beach) * 0.5);
	col = mix(col, sc, beach);
	col *= mix(vec3(1.0), vec3(0.74, 0.78, 0.9), t_cloud(p, TIME));
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
