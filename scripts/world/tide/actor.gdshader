shader_type spatial;
render_mode cull_back;
// 와일드 리프트 풍 캐릭터: 2단 명암 + 밝은 테두리 빛 + 선명한 색
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sat = 1.25;
uniform float gain = 1.0;
uniform float lift = 1.0;
uniform vec3 rim_col : source_color = vec3(1.0, 0.92, 0.72);
uniform float rim = 0.55;

void fragment() {
	vec4 c = texture(tex, UV) * tint;
	c.rgb = pow(c.rgb, vec3(1.0 / lift));
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = clamp(mix(vec3(g), c.rgb, sat), 0.0, 1.0);
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	EMISSION = rim_col * c.rgb * f * rim * smoothstep(-0.3, 0.5, NORMAL.y);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.03, 0.05, ndl) * 0.72 + smoothstep(0.48, 0.56, ndl) * 0.28;
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR * gain / PI;
}
