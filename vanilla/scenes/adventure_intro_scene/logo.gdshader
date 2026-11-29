shader_type canvas_item;

uniform sampler2D alpha_texture : filter_linear;
varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

void fragment() {
	COLOR = vec4(texture(TEXTURE, UV).rgb, texture(alpha_texture, UV).r) * canvas_tint;
}
