class_name SaveableParticle extends Entity

var age: float = 0.0

var seed: int
var rng := RandomNumberGenerator.new()

# GPUParticles2D.lifetime 描述单粒子寿命，不能同时表达一个更长的发射窗口。
# 这里单独保存每个发射器的发射持续时间；负数表示沿用原有的一次性行为。
var _emission_durations: Dictionary = {}
# 派生粒子在各自 _ready() 中才知道要启动哪些发射器，因此这份数据是重放配置，
# 不是 restore/post_restore 两阶段之间的临时传值。
var _particle_replay_states: Dictionary = {}

func _ready():
	# restore() 已在入树前写入 seed/age；读档时不能再次随机化。
	if not is_restoring:
		seed = randi()
		rng.seed = seed
	_apply_seed_to_particles()

func _process(delta: float):
	age += delta
	for particle_variant in _emission_durations:
		var particles := particle_variant as GPUParticles2D
		if not is_instance_valid(particles):
			continue
		var emission_duration: float = _emission_durations[particles]
		if particles.emitting and age >= emission_duration:
			particles.emitting = false

func save() -> Dictionary:
	var data := super.save()
	data["age"] = age
	data["seed"] = seed
	data["rng_state"] = rng.state
	data["particle_states"] = _save_particle_states()
	return data

func restore(data: Dictionary):
	super.restore(data)
	age = data.get("age", age)
	seed = data.get("seed", seed)
	rng.seed = seed
	rng.state = data.get("rng_state", rng.state)
	_particle_replay_states = data.get("particle_states", {})
	_restore_particle_states(_particle_replay_states)


func _get_particles() -> Array[GPUParticles2D]:
	var result: Array[GPUParticles2D] = []
	for node in find_children("*", "GPUParticles2D", true, false):
		result.append(node as GPUParticles2D)
	return result


func _apply_seed_to_particles() -> void:
	for particles in _get_particles():
		particles.use_fixed_seed = true
		particles.seed = seed


# 启动并按保存的 age 重放粒子。
# emission_duration >= 0 时，粒子只在该时间窗内持续发射；单粒子寿命仍由
# GPUParticles2D.lifetime 与 ParticleProcessMaterial.lifetime_randomness 决定。
func _start_particle(particles: GPUParticles2D, emission_duration: float = -1.0) -> void:
	var saved_state: Dictionary = _particle_replay_states.get(String(get_path_to(particles)), {})
	if emission_duration < 0.0:
		emission_duration = saved_state.get("emission_duration", -1.0)

	if emission_duration >= 0.0:
		_emission_durations[particles] = emission_duration
		_replay_finite_emission(particles, emission_duration)
		return

	particles.emitting = false
	particles.use_fixed_seed = true
	particles.seed = seed
	particles.preprocess = age
	particles.emitting = true
	particles.restart(true)


func _replay_finite_emission(particles: GPUParticles2D, emission_duration: float) -> void:
	particles.emitting = false
	particles.one_shot = false
	particles.use_fixed_seed = true
	particles.seed = seed
	particles.preprocess = 0.0
	particles.restart(true)

	var emitting_time := minf(age, emission_duration)
	particles.emitting = true
	if emitting_time > 0.0:
		particles.request_particles_process(emitting_time)

	if age >= emission_duration:
		particles.emitting = false
		var coast_time := age - emission_duration
		if coast_time > 0.0:
			particles.request_particles_process(coast_time)

	# 即使游戏正暂停，也让本帧提交刚刚重放出的 GPU 粒子。
	particles.request_particles_process(0.000001)


## 停止持续发射并记录时刻，已有粒子继续播放；停止时刻随重放配置存档。
func _stop_particle(particles: GPUParticles2D) -> void:
	_emission_durations[particles] = age
	particles.emitting = false


## 按时间判断所有粒子是否结束，不依赖 GPU 的 finished 信号。
func is_particle_effect_finished(particles: GPUParticles2D) -> bool:
	if particles.speed_scale <= 0.0:
		return false
	if _emission_durations.has(particles):
		return age >= float(_emission_durations[particles]) + particles.lifetime / particles.speed_scale
	if not particles.one_shot:
		return false
	# 一次性发射也可能分散在一个周期内，最后一颗粒子出生后还需完整寿命。
	var last_particle_phase := float(particles.amount - 1) / particles.amount
	last_particle_phase += particles.randomness / particles.amount
	var emission_duration := particles.lifetime * (1.0 - particles.explosiveness) * last_particle_phase
	return age >= (emission_duration + particles.lifetime) / particles.speed_scale


func _save_particle_states() -> Dictionary:
	var states := {}
	for particles in _get_particles():
		states[String(get_path_to(particles))] = {
			"amount_ratio": particles.amount_ratio,
			"position": particles.position,
			"rotation": particles.rotation,
			"scale": particles.scale,
			"emission_duration": _emission_durations.get(particles, -1.0),
		}
	return states


func _restore_particle_states(states: Dictionary) -> void:
	for particles in _get_particles():
		var state: Dictionary = states.get(String(get_path_to(particles)), {})
		particles.amount_ratio = state.get("amount_ratio", particles.amount_ratio)
		particles.position = state.get("position", particles.position)
		particles.rotation = state.get("rotation", particles.rotation)
		particles.scale = state.get("scale", particles.scale)

		# 这里只恢复节点属性。具体重放由派生类 _ready() 中的
		# _start_particle() 完成，此时节点已在树中，也已经知道发射窗口。
