shader_type spatial;
render_mode unshaded;
// 나무 잎 덩어리: 3단으로 끊어 칠한 색 + 붓자국 무늬 + 살랑임
#include "noise.gdshaderinc"
uniform vec3 c_top : source_color = vec3(0.72, 0.9, 0.3);
uniform vec3 c_mid : source_color = vec3(0.34, 0.68, 0.26);
uniform vec3 c_bot : source_color = vec3(0.13, 0.4, 0.3);
uniform vec3 sun_dir = vec3(-0.6, 0.75, -0.2);
uniform float sway = 1.0;
varying vec3 wn;
varying vec3 lp;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = VERTEX;
	float s = sin(TIME * 1.2 + w.x * 0.5 + w.y * 0.8) * 0.05 + sin(TIME * 2.3 + w.z * 0.9) * 0.02;
	VERTEX += NORMAL * s * sway;
	VERTEX.x += sin(TIME * 0.8 + w.z * 0.3) * 0.05 * sway;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wn);
	float l = dot(n, normalize(sun_dir)) * 0.5 + 0.5;
	l = l * 0.85 + n.y * 0.15;
	float dab = t_fbm(vec2(lp.x * 2.1 + lp.y * 2.6, lp.z * 2.1 - lp.y * 1.7));
	l += (dab - 0.5) * 0.55;
	vec3 c = c_bot;
	c = mix(c, c_mid, smoothstep(0.34, 0.39, l));
	c = mix(c, c_top, smoothstep(0.66, 0.71, l));
	// 덩어리 가장자리를 살짝 어둡게 (실루엣)
	float f = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	c = mix(c, c_bot * 0.72, smoothstep(0.72, 0.9, f) * 0.8);
	ALBEDO = c;
}
