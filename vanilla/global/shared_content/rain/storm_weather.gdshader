shader_type canvas_item;
render_mode unshaded;

// 一次读取原画面，按原版先覆盖黑色、再覆盖白色的顺序合成雷电照明。
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float darkness : hint_range(0.0, 1.0) = 1.0;
uniform float whiteness : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 scene = texture(screen_texture, SCREEN_UV);
	COLOR = vec4(mix(scene.rgb * (1.0 - darkness), vec3(1.0), whiteness), 1.0);
}

