shader_type canvas_item;
render_mode unshaded;

uniform sampler2D rain_texture : repeat_enable, filter_nearest;
uniform vec2 tile_size = vec2(100.0);
uniform vec2 velocity = vec2(-100.0, 500.0);
uniform float elapsed = 0.0;

void fragment() {
	vec2 rain_uv = (FRAGCOORD.xy - velocity * elapsed) / tile_size;
	COLOR *= texture(rain_texture, rain_uv);
}
