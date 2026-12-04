shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// (12-05) 캐릭터 그림을 바닥에 눕힌 몸 모양 그림자 (알비온처럼 비스듬히).
// 반투명 판은 캐릭터 화면 그림과 같이 쓰면 안 그려져서, 불투명 + 촘촘한 체크 구멍으로 반투명처럼 보이게 한다
uniform sampler2D tex : filter_linear;
uniform vec4 shade : source_color = vec4(0.03, 0.04, 0.07, 1.0);
uniform float opacity = 0.7;

void fragment() {
	float a = texture(tex, UV).a;
	if (a < 0.5) {
		discard;
	}
	float k = opacity * mix(0.65, 1.0, UV.y);
	// 4×4 순서 디더: k 만큼만 칠한다
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	int idx = p.x + p.y * 4;
	float th[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	if ((th[idx] + 0.5) / 16.0 > k) {
		discard;
	}
	ALBEDO = shade.rgb;
}
