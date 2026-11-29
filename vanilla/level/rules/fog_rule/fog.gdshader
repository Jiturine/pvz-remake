shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float fog_time;
instance uniform vec2 phase;
instance uniform float look;

void vertex() {
	float motion = 13.0 + 4.0 * sin(fog_time / 900.0 + phase.y)
		+ 8.0 * sin(fog_time / 500.0 + phase.x);
	// 原版先写入 int Color，浮点结果会朝零截断。
	float color_variant = floor(255.0 - look * 1.5 - motion * 1.5) / 255.0;
	float lightness = floor(255.0 - look - motion) / 255.0;
	COLOR.rgb *= vec3(color_variant, color_variant, lightness);
}
