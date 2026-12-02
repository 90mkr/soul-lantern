shader_type canvas_item;
// 혼이 된 장비·룬 그림 (12-02, 이슈 #18): 원래 그림을 옅은 푸른빛으로 물들이고 살짝 비치게, 둘레에 은은한 빛.
// 팀장님 선택 「옅게」: 어두운 곳 (40,70,110) · 중간 (120,180,225) · 밝은 곳 (225,245,255), 비침 0.62, 빛 0.55, 원래 색 25% 섞음
uniform float alpha_k = 0.62;
uniform float glow_k = 0.55;
uniform float keep = 0.25;

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float g = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	g = smoothstep(0.0, 0.62, g);
	vec3 dark = vec3(0.157, 0.275, 0.431);
	vec3 mid = vec3(0.471, 0.706, 0.882);
	vec3 hi = vec3(0.882, 0.961, 1.0);
	vec3 blue = g < 0.5 ? mix(dark, mid, g * 2.0) : mix(mid, hi, (g - 0.5) * 2.0);
	vec3 col = mix(blue, src.rgb, keep);
	// 둘레 빛: 둘레 여덟 곳의 알파를 모아 번지게 (천천히 일렁임)
	float wave = 0.8 + 0.35 * sin(TIME * 1.7);
	float r = 0.045;
	float ga = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		ga += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * r).a;
		ga += texture(TEXTURE, UV + vec2(cos(a + 0.39), sin(a + 0.39)) * r * 2.0).a * 0.5;
	}
	ga = clamp(ga / 12.0, 0.0, 1.0) * glow_k * wave;
	// 위로 피어오르는 옅은 기운
	float up = texture(TEXTURE, UV + vec2(0.01 * sin(TIME * 1.1), 0.05 + 0.02 * sin(TIME * 0.9))).a * 0.2 * glow_k;
	float body = src.a * alpha_k;
	float halo = max(ga, up) * (1.0 - src.a);
	vec3 outc = mix(mid, col, step(0.001, body) * (body / max(body + halo, 0.001)));
	COLOR = vec4(outc, clamp(body + halo, 0.0, 1.0)) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
