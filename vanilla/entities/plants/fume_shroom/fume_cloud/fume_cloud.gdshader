shader_type particles;

// 默认攻击距离为 340px
uniform float attack_distance_px : hint_range(60.0, 2000.0, 1.0) = 340.0;

uint hash_value(uint value) {
	value ^= value >> 16u;
	value *= 0x7feb352du;
	value ^= value >> 15u;
	value *= 0x846ca68bu;
	value ^= value >> 16u;
	return value;
}

float random_value(uint seed) {
	return float(hash_value(seed)) / 4294967295.0;
}

float field_x(float progress, float random_x) {
	float middle_x = mix(20.0, attack_distance_px - 40.0, random_x);
	if (progress <= 0.6) {
		return mix(0.0, middle_x, progress / 0.6);
	}
	float end_x = mix(25.0, attack_distance_px - 30.0, random_x);
	return mix(middle_x, end_x, (progress - 0.6) / 0.4);
}

float field_y(float progress, float random_y) {
	float start_y = mix(-5.0, 5.0, random_y);
	float end_y = mix(-20.0, 20.0, random_y);
	return mix(start_y, end_y, progress);
}

void start() {
	uint particle_seed = RANDOM_SEED ^ (NUMBER * 747796405u);
	float random_x = random_value(particle_seed + 1u);
	float random_y = random_value(particle_seed + 2u);
	float particle_scale = mix(0.7, 1.1, random_value(particle_seed + 3u));
	float lifetime_ratio = mix(5.0 / 6.0, 1.0, random_value(particle_seed + 4u));

	CUSTOM = vec4(0.0, random_x, random_y, lifetime_ratio);
	// 矩阵前两列是局部坐标轴：缩放它们改变粒子尺寸。
	TRANSFORM[0].xyz *= particle_scale;
	TRANSFORM[1].xyz *= particle_scale;
	// 第四列是平移量：叠加粒子出生时的位置曲线偏移。
	vec2 initial_field_position = vec2(field_x(0.0, random_x), field_y(0.0, random_y));
	TRANSFORM[3].xy += initial_field_position;
	VELOCITY = vec3(0.0);
	COLOR = vec4(1.0, 1.0, 1.0, 0.9);
}

void process() {
	float previous_progress = CUSTOM.x;
	float progress = min(previous_progress + DELTA / max(LIFETIME * CUSTOM.w, 0.0001), 1.0);
	vec2 previous_field = vec2(field_x(previous_progress, CUSTOM.y), field_y(previous_progress, CUSTOM.z));
	vec2 current_field = vec2(field_x(progress, CUSTOM.y), field_y(progress, CUSTOM.z));
	vec2 field_displacement = current_field - previous_field;
	TRANSFORM[3].xy += field_displacement;

	float fade = 1.0 - clamp((progress - 0.8) / 0.2, 0.0, 1.0);
	COLOR = vec4(1.0, 1.0, 1.0, 0.9 * fade);
	CUSTOM.x = progress;
}
