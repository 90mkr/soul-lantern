shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

// 작은 화면에 찍힌 입체 캐릭터를 도트처럼 보여 주는 판.
uniform sampler2D tex : filter_nearest, source_color;
uniform vec2 texel = vec2(0.0125);
uniform vec4 outline_col : source_color = vec4(0.13, 0.1, 0.09, 1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float flash = 0.0;
uniform float dim = 0.0;
uniform float fade = 1.0;   // 0 안 보임 ~ 1 다 보임 (점점이 드러난다)

void vertex() {
	// 항상 카메라를 바라본다 (캐릭터 몸통이 돌아도 판은 돌지 않음)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV;
	if (fade < 0.999) {
		// 도트 판에 맞춰 점점이 채워지며 나타난다
		vec2 cell = floor(uv / texel);
		float n0 = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		if (n0 > fade) {
			discard;
		}
	}
	vec4 c = texture(tex, uv);
	if (c.a < 0.5) {
		// 바깥쪽 한 칸에 진한 테두리
		float n = texture(tex, uv + vec2(texel.x, 0.0)).a + texture(tex, uv - vec2(texel.x, 0.0)).a
			+ texture(tex, uv + vec2(0.0, texel.y)).a + texture(tex, uv - vec2(0.0, texel.y)).a;
		if (n < 0.5) {
			discard;
		}
		c = outline_col;
	} else {
		c.rgb *= tint.rgb;
		// 색 단계를 조금 줄여 도트 느낌
		c.rgb = floor(c.rgb * 24.0 + 0.5) / 24.0;
	}
	c.rgb = mix(c.rgb, vec3(1.0), flash * 0.85);
	c.rgb = mix(c.rgb, vec3(0.22, 0.24, 0.3), dim * 0.7);
	ALBEDO = c.rgb;
}
