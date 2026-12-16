shader_type spatial;
render_mode unshaded, cull_front;
// 굵은 실루엣: 몸을 살짝 부풀려 뒷면만 그림
uniform float width = 0.02;
uniform vec4 color : source_color = vec4(0.1, 0.08, 0.16, 1.0);

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
