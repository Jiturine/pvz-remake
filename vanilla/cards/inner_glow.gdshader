shader_type canvas_item;

uniform float glow_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0);
uniform float glow_width : hint_range(0.5, 30.0) = 13.0;
uniform float corner_radius : hint_range(0.0, 10.0) = 3.3;

varying vec4 item_color;

void vertex() {
    item_color = COLOR;
}

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
    vec2 pixel = UV * size;
    vec2 depth = min(pixel, size - pixel) - vec2(0.5);
    vec2 falloff = 1.0 / (1.0 + exp((depth - glow_width * 0.5) / (glow_width * 0.18)));
    float edge = 1.0 - (1.0 - falloff.x) * (1.0 - falloff.y);
    vec2 corner = abs(pixel - size * 0.5) - size * 0.5 + vec2(1.0 + corner_radius);
    float distance_to_border = length(max(corner, vec2(0.0)))
        + min(max(corner.x, corner.y), 0.0) - corner_radius;
    edge *= 1.0 - smoothstep(-0.5, 0.5, distance_to_border);
    float strength = edge * glow_intensity * glow_color.a;
    base.rgb = mix(base.rgb, glow_color.rgb, strength);
    COLOR = base * item_color;
}
