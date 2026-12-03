shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

// (시험, 이슈 #33) 아르켄처럼 고해상도 3D를 도트 처리 없이 그대로 보여 주는 판.
// pixel_actor.gdshader 와 같은 이름의 값(tint·flash·dim·fade·texel)을 받는다.
uniform sampler2D tex : filter_linear, source_color;
uniform vec2 texel = vec2(0.002);
uniform vec4 tint : source_color = vec4(1.0);
uniform float flash = 0.0;
uniform float dim = 0.0;
uniform float fade = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV;
	if (fade < 0.999) {
		vec2 cell = floor(uv / vec2(0.01));
		float n0 = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		if (n0 > fade) {
			discard;
		}
	}
	vec4 c = texture(tex, uv);
	if (c.a < 0.5) {
		discard;
	}
	c.rgb *= tint.rgb;
	c.rgb = mix(c.rgb, vec3(1.0), flash * 0.85);
	c.rgb = mix(c.rgb, vec3(0.22, 0.24, 0.3), dim * 0.7);
	ALBEDO = c.rgb;
}
