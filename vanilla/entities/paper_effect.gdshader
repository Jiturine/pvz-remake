shader_type canvas_item;
render_mode unshaded;

// CanvasGroup 的合成纹理采用预乘透明度，不能再次乘透明度。
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

// 按原版顺序叠加四次绘制，输入、输出均使用预乘颜色。
vec4 over(vec4 foreground, vec4 background) {
	return foreground + background * (1.0 - foreground.a);
}

void fragment() {
	vec2 pixel = SCREEN_PIXEL_SIZE;
	float dark_alpha = textureLod(screen_texture, SCREEN_UV - pixel * vec2(4.0), 0.0).a;
	float lower_alpha = textureLod(screen_texture, SCREEN_UV - pixel * vec2(2.0), 0.0).a;
	float upper_alpha = textureLod(screen_texture, SCREEN_UV + pixel * vec2(2.0), 0.0).a;
	vec3 dark = vec3(122.0, 86.0, 58.0) / 255.0;
	vec3 edge = vec3(171.0, 135.0, 107.0) / 255.0;
	vec4 result = vec4(dark * dark_alpha, dark_alpha);
	result = over(vec4(edge * lower_alpha, lower_alpha), result);
	result = over(vec4(edge * upper_alpha, upper_alpha), result);
	vec4 source = textureLod(screen_texture, SCREEN_UV, 0.0);
	source.rgb *= vec3(255.0, 201.0, 160.0) / 255.0;
	result = over(source, result);
	if (result.a > 0.0001) {
		result.rgb /= result.a;
	}
	COLOR *= result;
}
