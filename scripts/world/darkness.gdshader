shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, blend_mix, shadows_disabled;

// 디아블로식 어둠: 바닥(높이 plane_y)에 닿는 지점을 기준으로
// 내 둘레 둥근 빛과 화면 안 횃불 둘레만 밝고 나머지는 어둡다.
uniform vec3 player_pos;
uniform float radius = 7.0;
uniform float feather = 0.45;          // 빛 가장자리 번지는 폭 (반지름 비율)
uniform vec4 dark_col : source_color = vec4(0.008, 0.01, 0.02, 0.86);
uniform float plane_y = 0.4;
uniform int torch_n = 0;
uniform vec4 torches[24];              // xyz 위치, w 반지름
uniform float torch_k = 0.55;          // 횃불 빛 세기 (살짝만 보이게)

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 dir = -normalize(INV_VIEW_MATRIX[2].xyz);   // 직교 카메라: 보는 방향이 어디서나 같다
	float t = (plane_y - wp.y) / dir.y;
	vec3 g = wp + dir * t;
	float d = distance(g.xz, player_pos.xz);
	float light = 1.0 - smoothstep(radius * (1.0 - feather), radius, d);
	for (int i = 0; i < 24; i++) {
		if (i >= torch_n) { break; }
		vec4 tc = torches[i];
		float dt = distance(g.xz, tc.xz);
		float tl = (1.0 - smoothstep(tc.w * 0.3, tc.w, dt)) * torch_k;
		light = max(light, tl);
	}
	ALBEDO = dark_col.rgb;
	ALPHA = dark_col.a * (1.0 - light);
}
