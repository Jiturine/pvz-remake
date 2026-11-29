shader_type particles;
render_mode disable_force, disable_velocity;

// 地面基准为发射器局部 Y，碎片各自保留一个随机地面偏移。
uniform float ground_y = 40.0;
uniform vec2 ground_jitter = vec2(-6.5, 6.5);
uniform vec2 emission_min = vec2(-25.0, -35.0);
uniform vec2 emission_max = vec2(25.0, 35.0);
uniform vec2 launch_speed = vec2(40.0, 80.0);
uniform float gravity = 700.0;
uniform float bounce = 0.4;
uniform float spin_speed = 1120.0;

float random_value(uint value) {
	value ^= value >> 16u;
	value *= 0x7feb352du;
	value ^= value >> 15u;
	value *= 0x846ca68bu;
	value ^= value >> 16u;
	return float(value) / 4294967295.0;
}

void start() {
	uint seed = RANDOM_SEED ^ (NUMBER * 747796405u);
	float direction = random_value(seed + 1u) * TAU;
	float speed = mix(launch_speed.x, launch_speed.y, random_value(seed + 2u));
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xy = mix(emission_min, emission_max,
		vec2(random_value(seed + 3u), random_value(seed + 4u)));
	VELOCITY = vec3(vec2(cos(direction), sin(direction)) * speed, 0.0);
	// xy 为年龄与角度，z 为固定碎片帧，w 为本粒子的落地高度。
	CUSTOM = vec4(0.0, random_value(seed + 5u) * TAU,
		min(floor(random_value(seed + 6u) * 9.0), 8.0) / 9.0,
		ground_y + mix(ground_jitter.x, ground_jitter.y, random_value(seed + 7u)));
	COLOR = vec4(1.0);
}

void process() {
	uint seed = RANDOM_SEED ^ (NUMBER * 747796405u);
	float previous = CUSTOM.x;
	float progress = min(previous + DELTA / LIFETIME, 1.0);
	VELOCITY.y += gravity * DELTA;
	TRANSFORM[3].xy += VELOCITY.xy * DELTA;
	if (TRANSFORM[3].y > CUSTOM.w) {
		TRANSFORM[3].y = CUSTOM.w;
		// 前 40% 保持反弹，随后在半程前降为零，同时衰减横向速度。
		float reflect_amount = bounce * (1.0 - clamp((progress - 0.4) / 0.1, 0.0, 1.0));
		VELOCITY.xy *= vec2(reflect_amount, -reflect_amount);
	}
	// 角速度在前半程线性降为零，积分后得到本帧旋转量。
	float begin = min(previous, 0.5);
	float end = min(progress, 0.5);
	float spin = mix(-spin_speed, spin_speed, random_value(seed + 8u));
	CUSTOM.y += radians(spin) * LIFETIME * ((end - end * end) - (begin - begin * begin));
	float size = mix(0.8, 0.9, random_value(seed + 9u));
	TRANSFORM[0].xy = vec2(cos(CUSTOM.y), sin(CUSTOM.y)) * size;
	TRANSFORM[1].xy = vec2(-sin(CUSTOM.y), cos(CUSTOM.y)) * size;
	COLOR.a = clamp((1.0 - progress) / 0.1, 0.0, 1.0);
	CUSTOM.x = progress;
	if (progress >= 1.0) {
		ACTIVE = false;
	}
}
