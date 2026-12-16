shader_type spatial;
render_mode unshaded;
// 바다: 얕은 청록 → 깊은 파랑, 해안선 거품 띠
#include "noise.gdshaderinc"
uniform vec3 shallow : source_color = vec3(0.33, 0.86, 0.8);
uniform vec3 mid : source_color = vec3(0.13, 0.6, 0.78);
uniform vec3 deep : source_color = vec3(0.07, 0.33, 0.6);
uniform vec3 foam : source_color = vec3(0.96, 1.0, 0.98);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float ang = atan(p.y, p.x);
	float d = length(p) - t_shore_r(p) - 1.1;
	vec3 c = mix(shallow, mid, smoothstep(0.0, 3.5, d));
	c = mix(c, deep, smoothstep(3.0, 12.0, d));
	float n = t_fbm(p * 0.3 + vec2(TIME * 0.06, TIME * 0.035));
	float n2 = t_fbm(p * 0.75 - vec2(TIME * 0.05, -TIME * 0.04));
	c += vec3(0.05, 0.08, 0.07) * smoothstep(0.52, 0.56, n) * (1.0 - smoothstep(0.56, 0.62, n));
	c += vec3(0.04, 0.06, 0.06) * smoothstep(0.6, 0.63, n2);
	float wob = t_fbm(p * 0.45) * 3.5;
	float wave = sin(d * 2.4 - TIME * 1.1 + wob);
	float band = smoothstep(0.82, 0.96, wave) * (1.0 - smoothstep(0.6, 4.2, d)) * smoothstep(-0.2, 0.3, d);
	float lap = 0.38 + 0.16 * sin(TIME * 1.1 + ang * 7.0 + wob);
	float shore = (1.0 - smoothstep(lap - 0.14, lap, d));
	c = mix(c, foam, clamp(band * 0.75 + shore * 0.9, 0.0, 1.0));
	ALBEDO = c;
}
