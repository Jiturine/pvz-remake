shader_type particles;
render_mode disable_force, disable_velocity;

uniform vec2 emission_x = vec2(-330.0, 260.0);
uniform float skew_x = 0.0;
uniform bool concentrate_x = false;
uniform float drift_x = 5.0;
uniform float scale_shoulder = 0.2;

float random_value(uint value) {
	value ^= value >> 16u;
	value *= 0x7feb352du;
	value ^= value >> 15u;
	value *= 0x846ca68bu;
	value ^= value >> 16u;
	return float(value) / 4294967295.0;
}

// 原版 FastInOutWeak 将均匀随机数向发射区的中间集中。
float centered_distribution(float sample_x) {
	float offset = 2.0 * sample_x - 1.0;
	return 0.5 + 0.5 * offset * abs(offset);
}

void start() {
	uint seed = RANDOM_SEED ^ (NUMBER * 747796405u);
	float x_sample = random_value(seed + 1u);
	if (concentrate_x) {
		x_sample = centered_distribution(x_sample);
	}
	float y = 135.0 * random_value(seed + 2u);
	float size = mix(0.3, 0.6, random_value(seed + 3u));
	float duration = mix(0.2, LIFETIME, random_value(seed + 4u));
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xy = vec2(mix(emission_x.x, emission_x.y, x_sample) + y * skew_x, y);
	TRANSFORM[0].x = size;
	TRANSFORM[1].y = size;
	VELOCITY = vec3(-drift_x * random_value(seed + 5u), mix(-2.0, 2.0, random_value(seed + 6u)), 0.0);
	// 分别记录经过时间、初始尺寸和实际寿命。
	CUSTOM = vec4(0.0, size, 0.0, duration);
	COLOR = vec4(1.0, 1.0, 1.0, 0.8);
}

void process() {
	CUSTOM.x += DELTA;
	float progress = CUSTOM.x / CUSTOM.w;
	if (progress >= 1.0) {
		ACTIVE = false;
	} else {
		TRANSFORM[3].xy += VELOCITY.xy * DELTA;
		// 缩放在半程达到峰值，前后两段对称。
		float rise = min(progress, 1.0 - progress);
		float scale_step = min(rise / scale_shoulder, 1.0)
			+ max(rise - scale_shoulder, 0.0) / (0.5 - scale_shoulder);
		float size = CUSTOM.y * (1.0 + scale_step / 3.0);
		TRANSFORM[0].x = size;
		TRANSFORM[1].y = size;
	}
}
