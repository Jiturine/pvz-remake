shader_type particles;
render_mode disable_force, disable_velocity;

uniform float effect_age = 0.0;
uniform float effect_seed = 0.0;
// 0：光束，1：光晕，2：闪光。
uniform int effect_kind = 0;
uniform int direction_offset = 0;
uniform float birth_time = 0.15;
uniform float flash_lifetime = 0.4;
uniform bool additive_flash = false;

float random_value(float index) {
	return fract(sin(index * 12.9898 + effect_seed * 0.017) * 43758.5453);
}

void process() {
	float image_scale = 0.0;
	float angle = 0.0;
	COLOR = vec4(1.0);
	if (effect_kind == 0) {
		// 每个纹理包含两个方向，各有两组四束光线。
		int group = int(INDEX) / 4;
		int direction = group % 2 + direction_offset;
		float elapsed = effect_age - (group < 2 ? 0.15 : 0.3) - float(int(INDEX) % 4) * 0.95;
		float progress = clamp(elapsed / 1.5, 0.0, 1.0);
		image_scale = elapsed >= 0.0 ? mix(0.4, 10.0, progress * progress) : 0.0;
		float spin = mix(group < 2 ? -60.0 : -70.0, group < 2 ? -30.0 : -41.0, random_value(float(INDEX) + float(direction_offset) * 16.0));
		float degrees = direction == 0 ? 0.0 : (direction == 1 ? 180.0 : (direction == 2 ? 90.0 : 270.0));
		angle = -radians(degrees + spin * elapsed);
		float brightness = float(direction + 1) * 0.1;
		COLOR = vec4(vec3(brightness), mix(0.7, 0.9, clamp(elapsed / 7.5, 0.0, 1.0)) * brightness);
	} else if (effect_kind == 1) {
		float elapsed = effect_age - birth_time;
		float progress = clamp(elapsed / 3.75, 0.0, 1.0);
		image_scale = elapsed >= 0.0 ? mix(0.1, 150.0, progress * progress) : 0.0;
	} else {
		float elapsed = effect_age - birth_time;
		float progress = clamp(elapsed / flash_lifetime, 0.0, 1.0);
		image_scale = elapsed >= 0.0 && elapsed < flash_lifetime ? mix(1.0, 25.0, progress) : 0.0;
		float alpha = (additive_flash ? 0.6 : 0.2) * min((1.0 - progress) * 2.0, 1.0);
		COLOR = additive_flash ? vec4(0.5, 0.5, 0.25, alpha * 0.5) : vec4(1.0, 1.0, 0.8, alpha);
	}
	TRANSFORM = mat4(1.0);
	TRANSFORM[0].xy = vec2(cos(angle), sin(angle)) * image_scale;
	TRANSFORM[1].xy = vec2(-sin(angle), cos(angle)) * image_scale;
}
