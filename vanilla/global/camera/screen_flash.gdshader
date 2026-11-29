shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform vec4 effect_color : source_color = vec4(1.0);
uniform float effect_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 sampled_color = texture(screen_texture, SCREEN_UV);
	COLOR = vec4(
		mix(sampled_color.rgb, effect_color.rgb, effect_strength),
		sampled_color.a
	);
}
