shader_type canvas_item;
render_mode unshaded;

uniform sampler2D base_texture : source_color, filter_linear;
uniform sampler2D base_mask : filter_linear;
uniform sampler2D shading_texture : source_color, filter_linear;
uniform sampler2D shading_mask : filter_linear;
uniform sampler2D caustic_texture : filter_linear, repeat_enable;
uniform float speed_scale = 1.0;
// MV 传入歌曲时间；关卡水面默认使用引擎时钟。
instance uniform float sample_time = -1.0;
uniform bool use_texture_alpha = false;
uniform float shading_strength : hint_range(0.0, 1.0) = 1.0;
uniform float caustic_strength : hint_range(0.0, 1.0) = 1.0;

const float PI_VALUE = 3.14159265359;
const vec2 CAUSTIC_GRID_SIZE = vec2(128.0, 64.0);

float caustic_source_alpha(vec2 generated_uv, float phase) {
	// UpdateWaterEffect 中 128×64 中间图对 256×256 灰度图的采样关系：
	// 横向覆盖整张噪声，纵向分别从上下两个方向覆盖半张。
	float noise_a = texture(caustic_texture, vec2(
		generated_uv.x + phase * 0.0390625,
		generated_uv.y * 0.5
	)).r;
	float noise_b = texture(caustic_texture, vec2(
		generated_uv.x - phase * 0.065104167,
		1.0 - generated_uv.y * 0.5 + phase * 0.048828125
	)).r;
	float value = (noise_a + noise_b) * 0.5;

	// 原版先生成白色中间纹理的 alpha，并在这里除以 3。
	if (value >= 160.0 / 255.0) {
		return (1.0 - 2.0 * (value - 160.0 / 255.0)) / 3.0;
	}
	if (value >= 128.0 / 255.0) {
		return 5.0 * (value - 128.0 / 255.0) / 3.0;
	}
	return 0.0;
}

float sample_caustic_intermediate(vec2 uv, float phase) {
	// 原版不是直接显示 256px 噪声，而是先生成 128×64 alpha 图，
	// 再以双线性过滤拉伸到约 704×150px。这里显式复现该低分辨率过滤。
	vec2 wrapped_uv = fract(uv);
	vec2 grid_position = wrapped_uv * CAUSTIC_GRID_SIZE - 0.5;
	vec2 cell = floor(grid_position);
	vec2 blend_factor = fract(grid_position);
	vec2 uv00 = (cell + vec2(0.5)) / CAUSTIC_GRID_SIZE;
	vec2 texel = 1.0 / CAUSTIC_GRID_SIZE;
	float a00 = caustic_source_alpha(uv00, phase);
	float a10 = caustic_source_alpha(uv00 + vec2(texel.x, 0.0), phase);
	float a01 = caustic_source_alpha(uv00 + vec2(0.0, texel.y), phase);
	float a11 = caustic_source_alpha(uv00 + texel, phase);
	return mix(mix(a00, a10, blend_factor.x), mix(a01, a11, blend_factor.x), blend_factor.y);
}

void fragment() {
	vec2 uv = UV;
	float phase = (sample_time >= 0.0 ? sample_time : TIME) * speed_scale;
	float x_phase = uv.x * 6.0 * PI_VALUE;
	float y_phase = uv.y * 6.0 * PI_VALUE;
	// 原版 15×5 网格的外圈顶点不参与扰动，避免水面轮廓脱离池壁。
	float edge_weight = smoothstep(0.0, 1.0 / 15.0, min(uv.x, 1.0 - uv.x))
		* smoothstep(0.0, 1.0 / 5.0, min(uv.y, 1.0 - uv.y));
	// Keep the opaque pool rim completely static.  In particular, the night
	// colour texture contains a black rim whose alpha does not distinguish it
	// from water, so the dedicated mask is the source of truth here.
	float water_effect_mask = texture(base_mask, uv).r;
	float effect_weight = edge_weight * water_effect_mask;

	vec2 base_offset = vec2(
		sin(y_phase + phase * 2.094395) * 0.002
			+ sin(y_phase + phase * 0.392699) * 0.005,
		sin(x_phase + phase * 2.855993) * 0.010
			+ sin(x_phase + phase * 0.349066) * 0.015
			+ sin(x_phase + phase * 0.392699) * 0.005
	) * effect_weight;

	vec2 shading_offset = vec2(
		sin(y_phase * 0.2 + phase * 2.094395) * 0.015
			+ sin(y_phase * 0.2 + phase * 0.392699) * 0.012,
		sin(x_phase * 0.2 + phase * 2.855993) * 0.005
			+ sin(x_phase * 0.2 + phase * 0.349066) * 0.015
			+ sin(x_phase * 0.2 + phase * 0.392699) * 0.020
	) * effect_weight;

	vec2 base_uv = uv + base_offset;
	vec2 shading_uv = uv + shading_offset;
	vec4 base = texture(base_texture, base_uv);
	base.a = use_texture_alpha ? base.a : texture(base_mask, base_uv).r;
	vec4 shading = texture(shading_texture, shading_uv);
	shading.a = use_texture_alpha ? shading.a : texture(shading_mask, shading_uv).r;
	shading.a *= shading_strength;

	vec3 water_rgb = mix(base.rgb, shading.rgb, shading.a);
	float water_alpha = base.a + shading.a * (1.0 - base.a);

	vec2 caustic_uv = uv + vec2(
		sin(y_phase + phase * 0.589049) * 0.004
			+ sin(y_phase + phase * 3.141593) * 0.005,
		sin(x_phase * 4.0 + phase * 7.139983) * 0.005
			+ sin(x_phase * 2.0 + phase * 0.872665) * 0.040
			+ sin(x_phase * 3.0 + phase * 0.981748) * 0.020
	) * effect_weight;
	float caustic_alpha = sample_caustic_intermediate(caustic_uv, phase);
	float side_alpha = mix(0.75, 0.50, smoothstep(0.47, 0.53, uv.x));
	caustic_alpha *= side_alpha * water_effect_mask * caustic_strength;

	COLOR = vec4(mix(water_rgb, vec3(1.0), caustic_alpha), water_alpha);
}
