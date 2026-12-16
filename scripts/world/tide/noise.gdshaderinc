// 새 게임 시험판 공용: 값 노이즈
float t_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float t_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = t_hash(i);
	float b = t_hash(i + vec2(1.0, 0.0));
	float c = t_hash(i + vec2(0.0, 1.0));
	float d = t_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float t_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * t_noise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return v / 0.9375;
}
// 천천히 흘러가는 구름 그림자 (땅·풀이 같이 씀)
float t_cloud(vec2 p, float t) {
	return smoothstep(0.5, 0.7, t_fbm(p * 0.055 + vec2(t * 0.012, t * 0.007)));
}
// 섬 가장자리까지의 거리 (각도마다 조금씩 다른 반지름) — tide_lab.gd 의 _shore_r 와 같은 식
float t_shore_r(vec2 p) {
	float a = atan(p.y, p.x);
	return 15.5 + 1.1 * sin(3.0 * a + 1.0) + 0.6 * sin(7.0 * a + 2.0);
}
