shader_type canvas_item;
render_mode unshaded;

uniform sampler2D base_texture : source_color, filter_linear;
uniform sampler2D base_mask : filter_linear;
uniform sampler2D shading_texture : source_color, filter_linear;
uniform sampler2D shading_mask : filter_linear;
uniform sampler2D caustic_texture : filter_linear, repeat_enable;
// MV 传入歌曲时间；关卡水面默认使用引擎时钟。
instance uniform float sample_time = -1.0;

const float PI_VALUE = 3.14159265359;
const vec2 POOL_GRID_SIZE = vec2(15.0, 5.0);
const vec2 CAUSTIC_GRID_SIZE = vec2(128.0, 64.0);
const vec2 CAUSTIC_DRAW_SIZE = vec2(704.0, 150.0);
const vec2 CAUSTIC_DRAW_OFFSET = vec2(10.0, 9.0);

vec2 vertex_offset(vec2 uv, int layer, float phase) {
	bool edge = uv.x < 0.0001 || uv.x > 0.9999 || uv.y < 0.0001 || uv.y > 0.9999;
	if (edge) {
		return vec2(0.0);
	}
	float wave1 = phase / 800.0;
	float wave2 = phase / 150.0;
	float wave3 = phase / 900.0;
	float wave4 = phase / 800.0;
	float wave5 = phase / 110.0;
	float x_phase = uv.x * 6.0 * PI_VALUE;
	float y_phase = uv.y * 6.0 * PI_VALUE;
	if (layer == 0) {
		return vec2(
			sin(y_phase + wave2) * 0.002 + sin(y_phase + wave1) * 0.005,
			sin(x_phase + wave5) * 0.010 + sin(x_phase + wave3) * 0.015 + sin(x_phase + wave4) * 0.005);
	}
	if (layer == 1) {
		return vec2(
			sin(y_phase * 0.2 + wave2) * 0.015 + sin(y_phase * 0.2 + wave1) * 0.012,
			sin(x_phase * 0.2 + wave5) * 0.005 + sin(x_phase * 0.2 + wave3) * 0.015 + sin(x_phase * 0.2 + wave4) * 0.020);
	}
	return vec2(
		sin(y_phase + wave1 * 1.5) * 0.004 + sin(y_phase + wave2 * 1.5) * 0.005,
		sin(x_phase * 4.0 + wave5 * 2.5) * 0.005
			+ sin(x_phase * 2.0 + wave3 * 2.5) * 0.040
			+ sin(x_phase * 3.0 + wave4 * 2.5) * 0.020);
}

vec2 triangle_interpolated_offset(vec2 uv, int layer, float phase) {
	vec2 grid = clamp(uv, vec2(0.0), vec2(1.0)) * POOL_GRID_SIZE;
	vec2 cell = min(floor(grid), POOL_GRID_SIZE - vec2(1.0));
	vec2 local = grid - cell;
	vec2 top_left_uv = cell / POOL_GRID_SIZE;
	vec2 bottom_right_uv = (cell + vec2(1.0)) / POOL_GRID_SIZE;
	vec2 top_left = vertex_offset(top_left_uv, layer, phase);
	vec2 bottom_right = vertex_offset(bottom_right_uv, layer, phase);
	if (local.y >= local.x) {
		vec2 bottom_left = vertex_offset((cell + vec2(0.0, 1.0)) / POOL_GRID_SIZE, layer, phase);
		return top_left * (1.0 - local.y)
			+ bottom_left * (local.y - local.x)
			+ bottom_right * local.x;
	}
	vec2 top_right = vertex_offset((cell + vec2(1.0, 0.0)) / POOL_GRID_SIZE, layer, phase);
	return top_left * (1.0 - local.x)
		+ bottom_right * local.y
		+ top_right * (local.x - local.y);
}

float caustic_source_alpha(vec2 uv, float counter) {
	float a = texture(caustic_texture, vec2(
		uv.x + counter / (10.0 * 256.0), uv.y * 0.5)).r;
	float b = texture(caustic_texture, vec2(
		uv.x - (counter + 1.0) / (6.0 * 256.0),
		1.0 - uv.y * 0.5 + counter / (8.0 * 256.0))).r;
	float value = (a + b) * 0.5;
	if (value >= 160.0 / 255.0) {
		return (1.0 - 2.0 * (value - 160.0 / 255.0)) / 3.0;
	}
	if (value >= 128.0 / 255.0) {
		return 5.0 * (value - 128.0 / 255.0) / 3.0;
	}
	return 0.0;
}

float caustic_intermediate(vec2 uv, float counter) {
	vec2 grid = fract(uv) * CAUSTIC_GRID_SIZE - 0.5;
	vec2 cell = floor(grid);
	vec2 factor = fract(grid);
	vec2 uv00 = (cell + vec2(0.5)) / CAUSTIC_GRID_SIZE;
	vec2 texel = 1.0 / CAUSTIC_GRID_SIZE;
	float a00 = caustic_source_alpha(uv00, counter);
	float a10 = caustic_source_alpha(uv00 + vec2(texel.x, 0.0), counter);
	float a01 = caustic_source_alpha(uv00 + vec2(0.0, texel.y), counter);
	float a11 = caustic_source_alpha(uv00 + texel, counter);
	return mix(mix(a00, a10, factor.x), mix(a01, a11, factor.x), factor.y);
}

float caustic_vertex_alpha(vec2 uv) {
	return (uv.x < 0.0001 || uv.x > 0.9999 || uv.y < 0.0001)
		? 32.0 / 255.0 : 48.0 / 255.0;
}

float triangle_interpolated_caustic_alpha(vec2 uv) {
	vec2 grid = clamp(uv, vec2(0.0), vec2(1.0)) * POOL_GRID_SIZE;
	vec2 cell = min(floor(grid), POOL_GRID_SIZE - vec2(1.0));
	vec2 local = grid - cell;
	float top_left = caustic_vertex_alpha(cell / POOL_GRID_SIZE);
	float bottom_right = caustic_vertex_alpha((cell + vec2(1.0)) / POOL_GRID_SIZE);
	if (local.y >= local.x) {
		float bottom_left = caustic_vertex_alpha((cell + vec2(0.0, 1.0)) / POOL_GRID_SIZE);
		return top_left * (1.0 - local.y)
			+ bottom_left * (local.y - local.x)
			+ bottom_right * local.x;
	}
	float top_right = caustic_vertex_alpha((cell + vec2(1.0, 0.0)) / POOL_GRID_SIZE);
	return top_left * (1.0 - local.x)
		+ bottom_right * local.y
		+ top_right * (local.x - local.y);
}

void fragment() {
	float counter = floor((sample_time >= 0.0 ? sample_time : TIME) * 100.0);
	float phase = counter * PI_VALUE;
	vec2 base_uv = UV + triangle_interpolated_offset(UV, 0, phase);
	vec2 shading_uv = UV + triangle_interpolated_offset(UV, 1, phase);
	vec4 base = texture(base_texture, base_uv);
	base.a = texture(base_mask, base_uv).r;
	vec4 shading = texture(shading_texture, shading_uv);
	shading.a = texture(shading_mask, shading_uv).r;
	vec3 result_rgb = mix(base.rgb, shading.rgb, shading.a);
	float result_alpha = base.a + shading.a * (1.0 - base.a);

	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	vec2 caustic_uv = (pixel - CAUSTIC_DRAW_OFFSET) / CAUSTIC_DRAW_SIZE;
	bool inside_caustic = caustic_uv.x >= 0.0 && caustic_uv.x <= 1.0
		&& caustic_uv.y >= 0.0 && caustic_uv.y <= 1.0;
	if (inside_caustic) {
		vec2 moved_uv = caustic_uv + triangle_interpolated_offset(caustic_uv, 2, phase);
		float caustic_alpha = caustic_intermediate(moved_uv, counter)
			* triangle_interpolated_caustic_alpha(caustic_uv);
		result_rgb = mix(result_rgb, vec3(1.0), caustic_alpha);
	}
	COLOR = vec4(result_rgb, result_alpha);
}
