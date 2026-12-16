shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// 풀 포기·꽃: 바람에 흔들리고, 캐릭터가 지나가면 눕는다
#include "noise.gdshaderinc"
uniform vec3 base_col : source_color = vec3(0.27, 0.53, 0.28);
uniform vec3 tip_col : source_color = vec3(0.6, 0.8, 0.36);
uniform vec3 actor = vec3(0.0, -99.0, 0.0);
uniform float flat_col = 0.0;
varying float h;
varying vec3 icol;
varying vec2 gp;

void vertex() {
	h = UV.y;
	icol = COLOR.rgb;
	vec3 w = VERTEX;
	gp = w.xz;
	float sway = sin(TIME * 1.5 + w.x * 0.55 + w.z * 0.4) * 0.07 + sin(TIME * 3.3 + w.x * 1.7 + w.z * 0.9) * 0.025;
	vec3 off = vec3(sway, 0.0, sway * 0.6);
	vec2 away = w.xz - actor.xz;
	float ad = length(away);
	float push = (1.0 - smoothstep(0.35, 1.1, ad));
	off.xz += normalize(away + vec2(0.001)) * push * 0.28;
	off.y -= push * 0.12;
	VERTEX += off * h * h;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	// 뒷면도 위를 보는 면처럼 칠한다 (뒤집힌 면이 어둡게 나오지 않게)
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 c = mix(base_col, tip_col, h) * icol;
	c = mix(c, icol, flat_col);
	c *= mix(vec3(1.0), vec3(0.74, 0.78, 0.9), t_cloud(gp, TIME));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
