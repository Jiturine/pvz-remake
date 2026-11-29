class_name ImitaterMorph extends SaveableParticle

const CLOUD_EMISSION_DURATION := 0.01
const PUFF_EMISSION_DURATION := 0.6

## 中央旋转云团发射器。
@export var clouds: GPUParticles2D
## 向外扩散的小烟团发射器。
@export var puffs: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(clouds, CLOUD_EMISSION_DURATION)
	_start_particle(puffs, PUFF_EMISSION_DURATION)


func _process(delta: float) -> void:
	super._process(delta)
	# XML 的 SystemAlpha 属于整个发射器：前 60% 保持不透明，随后整体淡出。
	var system_progress := clampf(age / PUFF_EMISSION_DURATION, 0.0, 1.0)
	puffs.self_modulate.a = 1.0 if system_progress <= 0.6 \
		else 1.0 - inverse_lerp(0.6, 1.0, system_progress)


	if is_particle_effect_finished(clouds) and is_particle_effect_finished(puffs):
		queue_free()
