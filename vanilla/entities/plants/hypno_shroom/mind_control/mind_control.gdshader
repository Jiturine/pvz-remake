shader_type particles;

const uint PARTICLE_COUNT = 20u;
const float EMITTER_RADIUS = 30.0;

float random_value(uint value) {
	value ^= value >> 16u;
	value *= 0x7feb352du;
	value ^= value >> 15u;
	value *= 0x846ca68bu;
	value ^= value >> 16u;
	return float(value) / 4294967295.0;
}

float particle_scale(float progress, float random_scale) {
	float small_scale = mix(0.3, 0.6, random_scale);
	float large_scale = mix(0.4, 0.8, random_scale);
	// 前半程变大、后半程缩回；同一粒子的随机缩放比例始终保持一致。
	float growth = 1.0 - abs(progress * 2.0 - 1.0);
	return mix(small_scale, large_scale, growth);
}


mat2 visual_basis(vec2 direction, float scale_value) {
	// 两列分别是贴图的 X/Y 轴；保留原版沿发射方向对齐后再旋转 180° 的朝向。
	return mat2(vec2(-direction.y, direction.x), -direction) * scale_value;
}

void start() {
	uint particle_seed = RANDOM_SEED ^ (NUMBER * 747796405u);
	float launch_angle = TAU * float(NUMBER % PARTICLE_COUNT) / float(PARTICLE_COUNT);
	vec2 direction = vec2(sin(launch_angle), cos(launch_angle));
	float speed = mix(100.0, 110.0, random_value(particle_seed + 1u));
	float random_scale = random_value(particle_seed + 2u);
	mat2 basis = visual_basis(direction, particle_scale(0.0, random_scale));

	// CUSTOM.x 为生命周期进度，yz 为不变的径向方向，w 为随机缩放采样。
	CUSTOM = vec4(0.0, direction, random_scale);
	TRANSFORM[3].xy += direction * EMITTER_RADIUS;
	TRANSFORM[0].xy = basis[0];
	TRANSFORM[1].xy = basis[1];
	VELOCITY = vec3(direction * speed, 0.0);
	COLOR = vec4(1.0);
}

void process() {
	float progress = min(CUSTOM.x + DELTA / LIFETIME, 1.0);
	float friction = 0.1 * min(progress / 0.4, 1.0);
	VELOCITY.xy *= 1.0 - friction;
	mat2 basis = visual_basis(CUSTOM.yz, particle_scale(progress, CUSTOM.w));
	TRANSFORM[0].xy = basis[0];
	TRANSFORM[1].xy = basis[1];
	CUSTOM.x = progress;
}
