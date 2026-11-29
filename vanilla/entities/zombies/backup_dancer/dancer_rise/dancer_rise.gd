class_name DancerRise extends SaveableParticle
## 伴舞僵尸出土特效

@export var dirt_splash: GPUParticles2D
@export var dirt_clumps: GPUParticles2D
@export var splash_spawn_ratio: Curve

func _ready() -> void:
	super._ready()
	_start_particle(dirt_splash, 1.8)
	_start_particle(dirt_clumps)
	_update_splash_emission()

func _process(delta: float) -> void:
	super._process(delta)
	_update_splash_emission()
	if is_particle_effect_finished(dirt_splash) and is_particle_effect_finished(dirt_clumps):
		queue_free()

func _update_splash_emission() -> void:
	# 前段逐渐扬起碎土，身体接近地面时达到峰值，随后停止发射。
	dirt_splash.amount_ratio = splash_spawn_ratio.sample(clampf(age / 2.0, 0.0, 1.0))
